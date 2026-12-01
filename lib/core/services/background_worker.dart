import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

/// 后台周期重调度任务名称
const String kRescheduleTaskUnique = 'chilleast_reschedule_periodic';
const String kRescheduleTaskName = 'rescheduleNotifications';

class BackgroundWorker {
  static bool _initialized = false;

  /// single-flight：正在进行的重排 future，并发调用直接复用
  static Future<void>? _rescheduleFuture;

  /// 上次成功重排的时间，用于短时间节流
  static DateTime? _lastRescheduleAt;

  /// 节流窗口：启动期多处会连续触发，2 秒内不重复注册
  static const Duration _rescheduleThrottle = Duration(seconds: 2);

  /// 测试注入点：替换真正的注册实现并重置合并/节流状态；传 null 还原生产行为。
  static Future<void> Function()? _testRescheduleAction;

  /// 仅用于测试：注入假注册实现（同时清空上一轮残留的合并/节流状态）。
  @visibleForTesting
  static void setRescheduleForTest(Future<void> Function()? action) {
    _testRescheduleAction = action;
    _rescheduleFuture = null;
    _lastRescheduleAt = null;
  }

  /// 在 main() 中尽早调用（目前仅 Android 需要滚动补定，iOS 本地通知由系统保障）
  static Future<bool> initialize(Function callbackDispatcher) async {
    if (!Platform.isAndroid) return true;
    if (_initialized) return true;
    try {
      await Workmanager().initialize(callbackDispatcher);
      _initialized = true;
      debugPrint('✅ Workmanager initialized');
      return true;
    } catch (e) {
      debugPrint('⚠️ Workmanager init failed: $e');
      return false;
    }
  }

  /// 注册周期任务：每 24 小时（受系统 Doze 影响，实际可能延迟）
  /// 仅在至少有一个提醒开启时注册，否则取消。
  ///
  /// 并发调用合并为同一次执行；成功后 [_rescheduleThrottle] 窗口内的重复调用
  /// 直接返回，避免启动期重复注册。调用方仍需自行加 3s 超时以防插件卡住。
  static Future<void> ensurePeriodicReschedule() {
    // 已有正在执行的注册，直接返回同一个 future（并发合并）
    final inflight = _rescheduleFuture;
    if (inflight != null) return inflight;

    // 上次成功后短时间内直接返回，消除启动期的重复注册风暴
    final last = _lastRescheduleAt;
    if (last != null && DateTime.now().difference(last) < _rescheduleThrottle) {
      return Future.value();
    }

    final future = _runReschedule();
    _rescheduleFuture = future;
    return future;
  }

  /// 执行一次注册：负责 single-flight 状态清理与成功时间记录。
  static Future<void> _runReschedule() async {
    try {
      await (_testRescheduleAction ?? _registerPeriodicReschedule)();
      _lastRescheduleAt = DateTime.now();
    } catch (e) {
      debugPrint('⚠️ periodic reschedule failed: $e');
    } finally {
      _rescheduleFuture = null;
    }
  }

  /// 真正的注册逻辑，保留原有容错行为不变。
  static Future<void> _registerPeriodicReschedule() async {
    if (!Platform.isAndroid) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final reminderMinutes = prefs.getInt('course_reminder_minutes') ?? 0;
      final hwHours = prefs.getDouble('homework_reminder_hours') ?? 0;
      final libMinutes = prefs.getInt('library_reminder_minutes') ?? 0;
      final hasAny = reminderMinutes > 0 || hwHours > 0 || libMinutes > 0;

      if (!hasAny) {
        try {
          await Workmanager().cancelByUniqueName(kRescheduleTaskUnique);
        } catch (_) {}
        return;
      }

      if (!_initialized) {
        debugPrint(
            '⚠️ Skip periodic registration: Workmanager is not initialized');
        return;
      }

      await Workmanager().registerPeriodicTask(
        kRescheduleTaskUnique,
        kRescheduleTaskName,
        frequency: const Duration(hours: 24),
        initialDelay: const Duration(hours: 12),
        constraints: Constraints(networkType: NetworkType.notRequired),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
        backoffPolicy: BackoffPolicy.exponential,
      );
      debugPrint('✅ Periodic reschedule registered (24h)');
    } catch (e) {
      debugPrint('⚠️ registerPeriodicTask failed: $e');
    }
  }

  static Future<void> cancelAll() async {
    try {
      await Workmanager().cancelByUniqueName(kRescheduleTaskUnique);
    } catch (_) {}
  }
}
