import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
import 'notification_service.dart';
import '../../features/timetable/services/timetable_storage.dart';
import '../../features/homework/services/homework_storage.dart';
import '../../features/library/services/library_storage.dart';
import '../../features/exam/services/exam_storage.dart';

/// 后台周期重调度任务名称
const String kRescheduleTaskUnique = 'chilleast_reschedule_periodic';
const String kRescheduleTaskName = 'rescheduleNotifications';

/// WorkManager 回调分发器（必须为顶层函数）
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      if (task == kRescheduleTaskName || task == kRescheduleTaskUnique) {
        // 后台 isolate 需重新初始化
        try {
          await NotificationService()
              .init()
              .timeout(const Duration(seconds: 5));
        } catch (e) {
          // 插件未初始化时继续 cancelAll 会造成“清空旧通知但无法恢复”。
          debugPrint('⚠️ BG NotificationService init failed: $e');
          return Future.value(false);
        }

        final prefs = await SharedPreferences.getInstance();
        final reminderMinutes = prefs.getInt('course_reminder_minutes') ?? 0;
        final hwHours = prefs.getDouble('homework_reminder_hours') ?? 0;
        final libMinutes = prefs.getInt('library_reminder_minutes') ?? 0;

        if (reminderMinutes <= 0 && hwHours <= 0 && libMinutes <= 0) {
          return Future.value(true);
        }

        // 先清理旧的
        await NotificationService().cancelAll();
        var allSucceeded = true;

        // 课程
        if (reminderMinutes > 0) {
          try {
            final storage = TimetableStorage();
            final has = await storage.hasLocalTimetable();
            if (has) {
              final courses = await storage.readCourseList();
              if (courses.isNotEmpty) {
                final firstWeekMonday =
                    await storage.resolveFirstWeekMonday();
                await NotificationService().scheduleCourseReminders(
                    courses, firstWeekMonday, reminderMinutes);
              }
            }
          } catch (e) {
            allSucceeded = false;
            debugPrint('⚠️ BG course reschedule failed: $e');
          }

          // 考试（跟上课通知一起走，按 reminderMinutes 提醒）
          try {
            final examStorage = ExamStorage();
            final exams = await examStorage.readExamList();
            if (exams.isNotEmpty) {
              await NotificationService()
                  .scheduleExamReminders(exams, reminderMinutes);
            }
          } catch (e) {
            allSucceeded = false;
            debugPrint('⚠️ BG exam reschedule failed: $e');
          }
        }

        // 作业
        if (hwHours > 0) {
          try {
            final hwStorage = HomeworkStorage();
            final list = await hwStorage.readHomeworkList();
            if (list.isNotEmpty) {
              final hwRepeatEnabled =
                  prefs.getBool('homework_repeat_enabled') ?? false;
              final hwRepeatInterval =
                  prefs.getInt('homework_repeat_interval_minutes') ?? 60;
              final hwRemindAfterDue =
                  prefs.getBool('homework_remind_after_due') ?? false;
              await NotificationService().scheduleHomeworkReminders(
                list,
                hwHours,
                repeatEnabled: hwRepeatEnabled,
                repeatIntervalMinutes: hwRepeatInterval,
                remindAfterDue: hwRemindAfterDue,
              );
            }
          } catch (e) {
            allSucceeded = false;
            debugPrint('⚠️ BG homework reschedule failed: $e');
          }
        }

        // 图书馆
        if (libMinutes > 0) {
          try {
            final reserves = await LibraryStorage.getCachedReserves();
            if (reserves.isNotEmpty) {
              await NotificationService()
                  .scheduleLibraryReminders(reserves, libMinutes);
            }
          } catch (e) {
            allSucceeded = false;
            debugPrint('⚠️ BG library reschedule failed: $e');
          }
        }

        if (allSucceeded) {
          try {
            await prefs.setInt('last_notification_reschedule_ts',
                DateTime.now().millisecondsSinceEpoch);
          } catch (_) {}
          debugPrint('✅ BG reschedule done');
        } else {
          debugPrint(
              '⚠️ BG reschedule incomplete; requesting WorkManager retry');
          return Future.value(false);
        }
      }
      return Future.value(true);
    } catch (e) {
      debugPrint('❌ BG task failed: $e');
      return Future.value(false);
    }
  });
}

class BackgroundWorker {
  static bool _initialized = false;

  /// 在 main() 中尽早调用（目前仅 Android 需要滚动补定，iOS 本地通知由系统保障）
  static Future<bool> initialize() async {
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
  /// 仅在至少有一个提醒开启时注册，否则取消
  static Future<void> ensurePeriodicReschedule() async {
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
    if (!Platform.isAndroid) return;
    try {
      await Workmanager().cancelByUniqueName(kRescheduleTaskUnique);
    } catch (_) {}
  }
}
