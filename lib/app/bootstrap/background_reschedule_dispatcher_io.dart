import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
import '../../core/services/background_worker.dart';
import '../../core/services/home_widget_service.dart';
import '../../core/services/notification_service.dart';
import '../app_settings_bootstrap.dart';
import 'startup_tasks.dart';
import '../../features/exam/services/exam_notification_scheduler.dart';
import '../../features/exam/services/exam_storage.dart';
import '../../features/homework/services/homework_notification_scheduler.dart';
import '../../features/homework/services/homework_storage.dart';
import '../../features/library/services/library_notification_scheduler.dart';
import '../../features/library/services/library_storage.dart';
import '../../features/timetable/services/course_notification_scheduler.dart';
import '../../features/timetable/services/timetable_storage.dart';

/// WorkManager 回调分发器（必须为顶层函数，运行在独立后台 isolate 中）。
@pragma('vm:entry-point')
void rescheduleCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      if (task == 'refreshWidgetBalance') {
        final ok = await _refreshWidgetBalanceInBackground();
        return Future.value(ok);
      }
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
        final liveOn = (prefs.getBool('course_live_enabled') ?? false) ||
            (prefs.getBool('flyme_live_enabled') ?? false);
        final hwRepeatEnabled =
            prefs.getBool('homework_repeat_enabled') ?? false;
        final storedHwMode = prefs.getString('homework_reminder_mode');
        final hwMode = (storedHwMode == 'follow_course' ||
                storedHwMode == 'repeat' ||
                storedHwMode == 'once')
            ? storedHwMode!
            : (hwRepeatEnabled ? 'repeat' : 'follow_course');

        if (reminderMinutes <= 0 && hwHours <= 0 && libMinutes <= 0) {
          return Future.value(true);
        }

        // 先清理旧的
        await NotificationService().cancelAll();
        var allSucceeded = true;

        // 课程 & 考试（开启实时通知时跳过传统通知）
        if (reminderMinutes > 0 && !liveOn) {
          try {
            final storage = TimetableStorage();
            final has = await storage.hasLocalTimetable();
            if (has) {
              final courses = await storage.readCourseList();
              if (courses.isNotEmpty) {
                final firstWeekMonday = await storage.resolveFirstWeekMonday();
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
        if (hwHours > 0 && !(hwMode == 'follow_course' && liveOn)) {
          try {
            final hwStorage = HomeworkStorage();
            final list = await hwStorage.readHomeworkList();
            if (list.isNotEmpty) {
              final isRepeat = hwMode == 'repeat';
              final hwRepeatInterval =
                  prefs.getInt('homework_repeat_interval_minutes') ?? 60;
              final hwRemindAfterDue =
                  prefs.getBool('homework_remind_after_due') ?? false;
              await NotificationService().scheduleHomeworkReminders(
                list,
                hwHours,
                repeatEnabled: isRepeat,
                repeatIntervalMinutes: hwRepeatInterval,
                remindAfterDue: isRepeat ? hwRemindAfterDue : false,
                useCourseChannel: hwMode == 'follow_course',
              );
            }
          } catch (e) {
            allSucceeded = false;
            debugPrint('⚠️ BG homework reschedule failed: $e');
          }
        }

        // 图书馆
        if (libMinutes > 0 && !liveOn) {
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

Future<bool> _refreshWidgetBalanceInBackground() async {
  try {
    await initializeNetwork();
    bootstrapAppSettings();

    final cardGateway = startupCampusApi.campusCard;
    var cardInfo = await cardGateway.getStoredCardInfo();
    try {
      cardInfo = await cardGateway.fetchRechargeInfo();
    } catch (e) {
      debugPrint('⚠️ BG campus card refresh failed: $e');
    }

    final eleGateway = startupCampusApi.electricity;
    final rooms = await eleGateway.getSavedRooms();
    final balances = await eleGateway.getSavedBalances();
    final roomSnapshots = <Map<String, dynamic>>[];

    for (var i = 0; i < rooms.length; i++) {
      final room = rooms[i];
      if (room == null) continue;
      var balance = i < balances.length ? balances[i] : null;
      try {
        final latest = await eleGateway.getBalance(
          areaName: room.areaName,
          buildingName: room.buildingName,
          roomId: room.roomId,
          mertype: room.mertype,
          slot: i,
        );
        balance = latest;
        await eleGateway.saveSavedBalance(latest, slot: i);
      } catch (e) {
        debugPrint('⚠️ BG electricity refresh failed for slot $i: $e');
      }
      roomSnapshots.add({
        'slot': i,
        'areaName': room.areaName,
        'buildingName': room.buildingName,
        'roomName': room.roomName,
        'roomId': room.roomId,
        'rawBalance': balance?.balance,
      });
    }

    final widgetService = HomeWidgetService();
    widgetService.updateCardBalanceCache(
      name: cardInfo?.name,
      idserial: cardInfo?.idserial,
      balance: cardInfo?.balance,
      hasInfo: cardInfo != null,
    );
    widgetService.updateElectricityBalanceCache(roomSnapshots);
    await widgetService.syncBalance();
    return true;
  } catch (e) {
    debugPrint('❌ BG balance refresh failed: $e');
    return false;
  }
}
