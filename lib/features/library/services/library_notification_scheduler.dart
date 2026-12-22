import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;
import '../../../core/services/notification_service.dart';

extension LibraryNotificationScheduler on NotificationService {
  /// 为图书馆预约安排提醒
  /// [reserves]: 预约列表
  /// [reminderMinutes]: 提前多少分钟提醒
  Future<void> scheduleLibraryReminders(
    List<LibraryReserveModel> reserves,
    int reminderMinutes,
  ) async {
    if (reminderMinutes <= 0 || reserves.isEmpty) return;

    final l10n = await getL10n();
    final now = DateTime.now();
    int scheduledCount = 0;

    for (var reserve in reserves) {
      final startTime = reserve.startTime;
      final reminderTime =
          startTime.subtract(Duration(minutes: reminderMinutes));

      final timeStr =
          '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}';
      final title = l10n.seatNumberNotificationTitle(timeStr, reserve.seatNum);
      final body = reserve.fullRoomName;

      // 如果提醒时间已经过了，检查是否需要补发
      if (!reminderTime.isAfter(now)) {
        // 如果在签到有效期内，补发提醒
        if (now.isBefore(startTime.add(const Duration(minutes: 15)))) {
          final prefs = await SharedPreferences.getInstance();
          final String makeupKey =
              'makeup_library_${reserve.id}_${startTime.millisecondsSinceEpoch}';

          if (prefs.getBool(makeupKey) != true) {
            final int makeupId = 350000000 +
                ((reserve.id.hashCode ^ startTime.millisecondsSinceEpoch)
                        .abs() %
                    10000000);

            await plugin.show(
              makeupId,
              title,
              body,
              NotificationDetails(
                android: AndroidNotificationDetails(
                  'library_reminder_channel',
                  l10n.libraryReminderChannelName,
                  channelDescription: l10n.libraryReminderChannelDesc,
                  importance: Importance.max,
                  priority: Priority.high,
                ),
              ),
              payload: 'library_${reserve.id}',
            );
            await prefs.setBool(makeupKey, true);
            logger.i(
                '📨 Makeup library notification sent for ${reserve.seatNum}');
          }
        }
        continue;
      }

      // 只安排未来 7 天内的预约
      if (reminderTime.isAfter(now.add(const Duration(days: 7)))) continue;

      // 生成图书馆通知 ID (3开头)
      final int notificationId =
          300000000 + (reserve.id.hashCode.abs() % 100000000);

      await zonedScheduleWithFallback(
        id: notificationId,
        title: title,
        body: body,
        scheduledDate: tz.TZDateTime.from(reminderTime, tz.local),
        notificationDetails: NotificationDetails(
          android: AndroidNotificationDetails(
            'library_reminder_channel',
            l10n.libraryReminderChannelName,
            channelDescription: l10n.libraryReminderChannelDesc,
            importance: Importance.max,
            priority: Priority.high,
            showWhen: true,
          ),
        ),
        payload: 'library_${reserve.id}',
      );

      scheduledCount++;
    }

    logger.i(
        '🚀 Scheduled $scheduledCount library reminders (Pre-notify: $reminderMinutes min)');
  }

}
