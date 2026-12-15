import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import '../../../core/services/notification_service.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../models/course_reminder_rule.dart';
import '../utils/date_calculator.dart';
import '../utils/week_parser.dart';
import 'course_reminder_storage.dart';

extension CourseNotificationScheduler on NotificationService {
  /// 为课程列表安排提醒
  /// [courses]: 课程列表
  /// [firstWeekMonday]: 本学期第一周周一
  /// [reminderMinutes]: 全局默认提前多少分钟提醒（<= 0 表示全局不提醒，但单课自定义规则仍生效）
  Future<void> scheduleCourseReminders(
    List<CourseModel> courses,
    DateTime firstWeekMonday,
    int reminderMinutes, {
    CourseReminderStorage? reminderStorage,
  }) async {
    final customRules =
        await (reminderStorage ?? CourseReminderStorage()).readRules();
    // 如果全局不提醒且没有针对任何课程的自定义提醒规则，直接返回
    if (reminderMinutes <= 0 && customRules.isEmpty) return;

    final l10n = await getL10n();
    final now = DateTime.now();
    int scheduledCount = 0;

    for (var course in courses) {
      // 解析周次
      final weeks = WeekParser.parseWeeks(course.weeks);

      for (final weekNum in weeks) {
        // 计算此课次的最优先提醒规则
        final rule = CourseReminderStorage.resolveEffectiveRule(
          rules: customRules,
          courseName: course.name,
          week: weekNum,
          dayOfWeek: course.dayOfWeek,
          startPeriod: course.startPeriod,
        );

        // 如果规则明确关闭了本节课提醒，跳过
        if (rule != null && rule.isDisabled) {
          continue;
        }

        // 计算这一周这一天的日期
        final date = DateCalculator.calculateDate(
          firstWeekMonday: firstWeekMonday,
          weekNumber: weekNum,
          dayOfWeek: course.dayOfWeek,
        );

        // 获取该节次的开始时间
        final timeMap = DateCalculator.getSectionTime(course.startPeriod);
        final tod = timeMap['start']!;

        final startTime = DateTime(
          date.year,
          date.month,
          date.day,
          tod.hour,
          tod.minute,
        );

        // 计算最终提醒时间及相对于上课时间的总偏移量（负数为提前，正数为延后）
        final DateTime reminderTime;
        final int totalOffsetFromStartTime;

        if (rule != null) {
          if (rule.baseTime == ReminderBaseTime.settings) {
            // 相对于设置里的默认提前提醒时间
            final base =
                startTime.subtract(Duration(minutes: reminderMinutes));
            reminderTime = base.add(Duration(minutes: rule.offsetMinutes));
            totalOffsetFromStartTime = -reminderMinutes + rule.offsetMinutes;
          } else {
            // 相对于正式上课时间
            reminderTime = startTime.add(Duration(minutes: rule.offsetMinutes));
            totalOffsetFromStartTime = rule.offsetMinutes;
          }
        } else {
          // 无自定义规则走全局默认
          if (reminderMinutes <= 0) continue;
          reminderTime =
              startTime.subtract(Duration(minutes: reminderMinutes));
          totalOffsetFromStartTime = -reminderMinutes;
        }

        // 如果提醒时间已经过了，检查是否需要补发
        if (!reminderTime.isAfter(now)) {
          // 提前提醒在开课前打开 App 可补发；延后提醒在开课后 30 分钟内打开 App 可补发
          final shouldMakeup = totalOffsetFromStartTime <= 0
              ? now.isBefore(startTime)
              : now.isBefore(startTime.add(const Duration(minutes: 30)));

          if (shouldMakeup) {
            final prefs = await SharedPreferences.getInstance();
            final String makeupKey =
                'makeup_course_${course.id}_${date.year}_${date.month}_${date.day}_${startTime.hour}_${startTime.minute}';

            if (prefs.getBool(makeupKey) != true) {
              final int makeupId = 150000000 +
                  ((course.id.hashCode ^ startTime.millisecondsSinceEpoch)
                          .abs() %
                      10000000);
              final timeStr =
                  '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}';

              String bodyText = course.classroom;
              if (totalOffsetFromStartTime > 0) {
                final prefix = '已上课${totalOffsetFromStartTime}分钟';
                bodyText = bodyText.isNotEmpty ? '[$prefix] $bodyText' : '[$prefix]';
              }

              await plugin.show(
                makeupId,
                '$timeStr ${course.name}',
                bodyText,
                NotificationDetails(
                  android: AndroidNotificationDetails(
                    'course_reminder_channel',
                    l10n.classReminderChannelName,
                    channelDescription: l10n.classReminderChannelDesc,
                    importance: Importance.max,
                    priority: Priority.high,
                  ),
                ),
                payload: 'course_${course.id}',
              );
              await prefs.setBool(makeupKey, true);
              logger
                  .i('📨 Makeup course notification sent for ${course.name}');
            }
          }
          continue;
        }

        // 我们只安排未来 14 天内的，防止超出安卓限制 (500个)
        if (reminderTime.isAfter(now.add(const Duration(days: 14)))) continue;

        // 生成通知 ID (课程使用1开头)
        final int notificationId = 100000000 +
            (course.id.hashCode.abs() +
                        reminderTime.millisecondsSinceEpoch ~/ 60000)
                    .toInt() %
                100000000;

        final timeStr =
            '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}';

        String bodyText = course.classroom;
        if (totalOffsetFromStartTime > 0) {
          final prefix = '已上课${totalOffsetFromStartTime}分钟';
          bodyText = bodyText.isNotEmpty ? '[$prefix] $bodyText' : '[$prefix]';
        } else if (rule != null && totalOffsetFromStartTime < 0) {
          final prefix = '提前${totalOffsetFromStartTime.abs()}分钟';
          bodyText = bodyText.isNotEmpty ? '[$prefix] $bodyText' : '[$prefix]';
        }

        await zonedScheduleWithFallback(
          id: notificationId,
          title: '$timeStr ${course.name}', // 18:20 材料力学
          body: bodyText, // [地点 / 偏移备注]
          scheduledDate: tz.TZDateTime.from(reminderTime, tz.local),
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              'course_reminder_channel',
              l10n.classReminderChannelName,
              channelDescription: l10n.classReminderChannelDesc,
              importance: Importance.max,
              priority: Priority.high,
              showWhen: true,
            ),
          ),
          payload: 'course_${course.id}',
        );

        scheduledCount++;
      }
    }

    logger.i(
        '🚀 Scheduled $scheduledCount course reminders (Default: $reminderMinutes min, Custom rules: ${customRules.length})');
  }

}
