import 'dart:io';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../l10n/app_localizations.dart';
import 'package:logger/logger.dart';
import '../plugins/plugin_notification_bridge.dart';

final notificationServiceProvider =
    Provider<NotificationService>((ref) => NotificationService());

class NotificationService {
  NotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    Logger? logger,
  })  : _notificationsPlugin = plugin ?? FlutterLocalNotificationsPlugin(),
        _logger = logger ?? Logger();

  NotificationService.withDeps({
    FlutterLocalNotificationsPlugin? plugin,
    Logger? logger,
  }) : this(plugin: plugin, logger: logger);

  final FlutterLocalNotificationsPlugin _notificationsPlugin;
  final Logger _logger;

  FlutterLocalNotificationsPlugin get plugin => _notificationsPlugin;
  Logger get logger => _logger;

  Future<AppLocalizations> getL10n() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final code = prefs.getString('app_language_code');
      if (code != null && code != 'system') {
        return lookupAppLocalizations(Locale(code));
      }
    } catch (_) {}
    try {
      final platformLocale = WidgetsBinding.instance.platformDispatcher.locale;
      return lookupAppLocalizations(platformLocale);
    } catch (_) {
      return lookupAppLocalizations(const Locale('zh'));
    }
  }

  Future<void> init() async {
    // 1. 初始化时区数据
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Shanghai'));

    // 2. 平台初始化设置
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const DarwinInitializationSettings initializationSettingsIOS =
        DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    // 3. 整体初始化
    const InitializationSettings initializationSettings =
        InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsIOS,
    );

    await _notificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (NotificationResponse response) {
        PluginNotificationBridge.handleNotificationResponse(
          response,
          plugin: _notificationsPlugin,
        );
        debugPrint('Notification clicked: ${response.payload}');
      },
    );

    // 4. 不在启动时自动请求权限，改为在设置页开启通知时按需申请
    // 避免一启动就弹窗的 bad UX
  }

  // ==================== 权限检查与申请 (P0) ====================

  /// 检查通知总开关是否开启 (Android 侧)
  Future<bool> areNotificationsEnabled() async {
    if (kIsWeb) return true;
    if (Platform.isAndroid) {
      try {
        final android =
            _notificationsPlugin.resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>();
        final enabled = await android?.areNotificationsEnabled();
        return enabled ?? true;
      } catch (e) {
        _logger.w('⚠️ areNotificationsEnabled check failed: $e');
        return true;
      }
    }
    return true;
  }

  /// 检查是否可调度精确闹钟 (Android 12+)
  /// 返回 true 表示已授权可使用 exactAllowWhileIdle，false 表示需降级或引导用户
  Future<bool> canScheduleExactAlarms() async {
    if (kIsWeb) return true;
    if (!Platform.isAndroid) return true;
    try {
      final android =
          _notificationsPlugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      final can = await android?.canScheduleExactNotifications();
      // can == null 表示系统版本 < S (无需此权限) 或插件未实现，视为可调度
      if (can == null) return true;
      return can;
    } catch (e) {
      _logger.w('⚠️ canScheduleExactNotifications check failed: $e');
      return true;
    }
  }

  /// 请求精确闹钟权限，跳转到系统“闹钟与提醒”设置页
  /// 返回 true 表示已发起请求（不代表用户已同意，需再次 canScheduleExactAlarms 检查）
  Future<bool> requestExactAlarmsPermission() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      final android =
          _notificationsPlugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      final result = await android?.requestExactAlarmsPermission();
      return result ?? false;
    } catch (e) {
      _logger.w('⚠️ requestExactAlarmsPermission failed: $e');
      return false;
    }
  }

  /// 请求通知权限 (Android 13+)
  Future<bool> requestNotificationsPermission() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      final android =
          _notificationsPlugin.resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      final result = await android?.requestNotificationsPermission();
      return result ?? false;
    } catch (e) {
      _logger.w('⚠️ requestNotificationsPermission failed: $e');
      return false;
    }
  }

  /// 获取当前应使用的调度模式：有精确权限用 exact，无则降级为 inexact
  Future<AndroidScheduleMode> _resolveScheduleMode() async {
    final canExact = await canScheduleExactAlarms();
    if (canExact) return AndroidScheduleMode.exactAllowWhileIdle;
    _logger
        .w('⚠️ Exact alarm not permitted, fallback to inexactAllowWhileIdle');
    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  /// 带降级重试的 zonedSchedule 封装
  Future<void> zonedScheduleWithFallback({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required String payload,
  }) async {
    final mode = await _resolveScheduleMode();
    try {
      await _notificationsPlugin.zonedSchedule(
        id,
        title,
        body,
        scheduledDate,
        notificationDetails,
        androidScheduleMode: mode,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        payload: payload,
      );
    } on Exception catch (e) {
      // SecurityException 等精确闹钟被拒时，降级为非精确重试一次
      final msg = e.toString();
      final isSecurityIssue = msg.contains('SecurityException') ||
          msg.contains('exact') ||
          msg.contains('SCHEDULE_EXACT_ALARM') ||
          msg.contains('ALARM');
      if (isSecurityIssue && mode == AndroidScheduleMode.exactAllowWhileIdle) {
        _logger.w('⚠️ exactAllowWhileIdle failed ($e), retry with inexact');
        try {
          await _notificationsPlugin.zonedSchedule(
            id,
            title,
            body,
            scheduledDate,
            notificationDetails,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
            payload: payload,
          );
          return;
        } catch (e2) {
          _logger.e('❌ inexact fallback also failed: $e2');
          rethrow;
        }
      }
      _logger.e('❌ zonedSchedule failed: $e');
      rethrow;
    }
  }

  /// 获取待处理通知数量 (用于调试/体检页)
  Future<int> getPendingCount() async {
    try {
      final pending = await _notificationsPlugin.pendingNotificationRequests();
      return pending.length;
    } catch (e) {
      _logger.w('⚠️ getPendingCount failed: $e');
      return 0;
    }
  }

  /// 取消所有已安排的通知
  Future<void> cancelAll() async {
    await _notificationsPlugin.cancelAll();
    _logger.i('✅ All scheduled notifications cancelled');
  }

  /// 取消单条作业的所有排程通知
  Future<void> cancelHomeworkReminders(String homeworkId) async {
    final int baseOffset = (homeworkId.hashCode.abs() % 4000000) * 20;
    for (int i = 0; i < 20; i++) {
      try {
        await _notificationsPlugin.cancel(200000000 + baseOffset + i);
      } catch (_) {}
    }
  }
}
