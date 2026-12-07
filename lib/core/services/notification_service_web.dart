import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../l10n/app_localizations.dart';
import '../../l10n/app_localizations_zh.dart';

final notificationServiceProvider =
    Provider<NotificationService>((ref) => NotificationService());

/// Web no-op stub for [NotificationService].
class NotificationService {
  NotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    Logger? logger,
  });

  NotificationService.withDeps({
    FlutterLocalNotificationsPlugin? plugin,
    Logger? logger,
  });

  FlutterLocalNotificationsPlugin get plugin =>
      throw UnsupportedError('NotificationService is not supported on Web.');

  Logger get logger => Logger();

  Future<AppLocalizations> getL10n() async => AppLocalizationsZh();

  Future<void> init() async {}

  Future<bool> areNotificationsEnabled() async => false;

  Future<bool> canScheduleExactAlarms() async => false;

  Future<bool> requestExactAlarmsPermission() async => false;

  Future<bool> requestNotificationsPermission() async => false;

  Future<void> zonedScheduleWithFallback({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required String payload,
  }) async {}

  Future<int> getPendingCount() async => 0;

  Future<void> cancelAll() async {}

  Future<void> cancelHomeworkReminders(String homeworkId) async {}
}
