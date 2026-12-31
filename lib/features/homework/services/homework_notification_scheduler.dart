import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import '../../../core/services/notification_service.dart';
import '../../../l10n/app_localizations.dart';
import 'package:chilleast_core/chilleast_core.dart';

extension HomeworkNotificationScheduler on NotificationService {
  /// 格式化作业截止倒计时文案
  String _formatHomeworkRemainingTime(AppLocalizations l10n, Duration duration) {
    if (duration.inMinutes < 60) {
      final mins = duration.inMinutes <= 0 ? 1 : duration.inMinutes;
      return l10n.minutesCount(mins);
    }
    final hours = duration.inHours;
    final mins = duration.inMinutes % 60;
    if (mins == 0) {
      return l10n.hoursCount('$hours');
    }
    return '${l10n.hoursCount('$hours')}${l10n.minutesCount(mins)}';
  }

  /// 为作业列表安排提醒
  /// [homeworks]: 作业列表
  /// [advanceHours]: 提前多少小时提醒
  /// [repeatEnabled]: 是否在完成前重复提醒
  /// [repeatIntervalMinutes]: 重复提醒间隔（分钟）
  /// [remindAfterDue]: 截止后是否继续提醒
  /// [useCourseChannel]: 是否复用课程提醒通道（跟随上课设置时使用）
  Future<void> scheduleHomeworkReminders(
    List<HomeworkModel> homeworks,
    double advanceHours, {
    bool repeatEnabled = false,
    int repeatIntervalMinutes = 60,
    bool remindAfterDue = false,
    bool useCourseChannel = false,
  }) async {
    if (advanceHours <= 0) return;

    final l10n = await getL10n();
    final channelId = useCourseChannel
        ? 'course_reminder_channel'
        : 'homework_reminder_channel';
    final channelName = useCourseChannel
        ? l10n.classReminderChannelName
        : l10n.homeworkReminderChannelName;
    final channelDesc = useCourseChannel
        ? l10n.classReminderChannelDesc
        : l10n.homeworkReminderChannelDesc;
    final now = DateTime.now();
    final prefs = await SharedPreferences.getInstance();
    int scheduledCount = 0;

    for (var hw in homeworks) {
      if (hw.status != HomeworkStatus.pending || hw.endTime == null) continue;
      final endTime = hw.endTime!;

      // 首次提醒时间
      final firstReminderTime =
          endTime.subtract(Duration(minutes: (advanceHours * 60).toInt()));

      // 确定所有提醒候选时间点
      final List<DateTime> reminderTimes = [];
      if (!repeatEnabled || repeatIntervalMinutes <= 0) {
        reminderTimes.add(firstReminderTime);
      } else {
        final interval = Duration(minutes: repeatIntervalMinutes);
        DateTime current = firstReminderTime;

        // 截止后提醒的最大上限：如果开启逾期提醒，截止后最多持续 24 小时
        final cutoffTime = remindAfterDue
            ? endTime.add(const Duration(hours: 24))
            : endTime;

        // 限制每个作业最多排程 10 个提醒槽位，防止消耗系统全局闹钟限额
        const int maxRemindersPerHw = 10;
        int count = 0;
        while (!current.isAfter(cutoffTime) && count < maxRemindersPerHw) {
          reminderTimes.add(current);
          current = current.add(interval);
          count++;
        }
      }

      // 1. 如果有过去的时间点，检查是否需要补发最新一条
      final pastTimes = reminderTimes.where((t) => !t.isAfter(now)).toList();
      if (pastTimes.isNotEmpty) {
        final latestPast = pastTimes.last;
        final isOverdue = now.isAfter(endTime);
        final canMakeup = !isOverdue ||
            (remindAfterDue &&
                now.isBefore(endTime.add(const Duration(hours: 24))));

        if (canMakeup) {
          final String makeupKey =
              'makeup_hw_${hw.id}_${latestPast.millisecondsSinceEpoch ~/ 60000}';

          if (prefs.getBool(makeupKey) != true) {
            final int makeupId = 250000000 +
                ((hw.id.hashCode ^ latestPast.millisecondsSinceEpoch).abs() %
                    10000000);

            String body;
            if (isOverdue) {
              body = l10n.homeworkOverdueNotice;
            } else {
              final remaining = endTime.difference(now);
              final timeLabel = _formatHomeworkRemainingTime(l10n, remaining);
              body = l10n.homeworkDueInLessThan(timeLabel);
            }

            await plugin.show(
              makeupId,
              '${hw.title} ${hw.courseName}',
              body,
              NotificationDetails(
                android: AndroidNotificationDetails(
                  channelId,
                  channelName,
                  channelDescription: channelDesc,
                  importance: Importance.max,
                  priority: Priority.high,
                ),
              ),
              payload: 'homework_${hw.id}',
            );
            await prefs.setBool(makeupKey, true);
            logger.i('📨 Makeup homework notification sent for ${hw.title}');
          }
        }
      }

      // 2. 为未来的时间点安排排程
      final futureTimes = reminderTimes.where((t) => t.isAfter(now)).toList();
      for (int i = 0; i < futureTimes.length; i++) {
        final reminderTime = futureTimes[i];

        // 只安排未来 7 天内的通知
        if (reminderTime.isAfter(now.add(const Duration(days: 7)))) continue;

        // 生成通知 ID (2开头)
        // 基础作业哈希槽（每个作业分配20个slot，i对应 slotIndex）
        final int baseOffset = (hw.id.hashCode.abs() % 4000000) * 20;
        final int notificationId = 200000000 + baseOffset + (i % 20);

        String body;
        if (reminderTime.isAfter(endTime)) {
          body = l10n.homeworkOverdueNotice;
        } else {
          final remaining = endTime.difference(reminderTime);
          final timeLabel = _formatHomeworkRemainingTime(l10n, remaining);
          body = l10n.homeworkDueIn(timeLabel);
        }

        await zonedScheduleWithFallback(
          id: notificationId,
          title: '${hw.title} ${hw.courseName}',
          body: body,
          scheduledDate: tz.TZDateTime.from(reminderTime, tz.local),
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              channelId,
              channelName,
              channelDescription: channelDesc,
              importance: Importance.max,
              priority: Priority.high,
              showWhen: true,
            ),
          ),
          payload: 'homework_${hw.id}',
        );

        scheduledCount++;
      }
    }

    logger.i(
        '🚀 Scheduled $scheduledCount homework reminders (Advance: $advanceHours h, Repeat: $repeatEnabled, Interval: $repeatIntervalMinutes min, Overdue: $remindAfterDue)');
  }
}
