import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/contracts/backup_contracts.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/cloudisk/services/cloud_backup_contracts.dart';
import '../../features/cloudisk/services/cloud_backup_manager.dart';
import '../../features/deepseek/providers/deepseek_provider.dart';
import '../../features/exam/providers/exam_provider.dart';
import '../../features/exam/services/exam_notification_scheduler.dart';
import '../../features/exam/services/exam_storage.dart';
import '../../features/homework/providers/homework_provider.dart';
import '../../features/homework/services/homework_notification_scheduler.dart';
import '../../features/homework/services/homework_storage.dart';
import '../../features/library/services/library_notification_scheduler.dart';
import '../../features/library/services/library_storage.dart';
import '../../features/profile/providers/profile_hooks.dart';
import '../../features/profile/providers/settings_provider.dart';
import '../../features/profile/services/backup_export_service.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../../features/timetable/providers/timetable_settings_provider.dart';
import '../../features/timetable/providers/timetable_status_provider.dart';
import '../../features/timetable/services/course_notification_scheduler.dart';
import '../../features/timetable/services/course_reminder_storage.dart';
import '../../features/timetable/services/timetable_service.dart';
import '../../features/timetable/services/timetable_storage.dart';
import '../../features/timetable/services/timetable_subscription_service.dart';
import '../../features/timetable/utils/course_color_utils.dart';
import '../../features/workspace/providers/campus_card_cache_provider.dart';
import '../../features/workspace/providers/electricity_cache_provider.dart';

/// App-layer [CloudBackupSerializer] backed by [BackupExportService].
class AppCloudBackupSerializer implements CloudBackupSerializer {
  const AppCloudBackupSerializer();

  @override
  String get modernBackupFormat => BackupExportService.modernBackupFormat;

  @override
  String get legacyBackupFormat => BackupExportService.legacyBackupFormat;

  @override
  Future<void> clearUnknownFields() => BackupExportService.clearUnknownFields();

  @override
  Map<String, dynamic> parseBackupJson(String jsonStr) =>
      BackupExportService.parseBackupJson(jsonStr);

  @override
  Future<void> applyBackupData(Map<String, dynamic> backup) =>
      BackupExportService.applyBackupData(backup);

  @override
  Future<Map<String, dynamic>> buildBackupData({required String format}) =>
      BackupExportService.buildBackupData(format: format);
}

/// Profile feature hook overrides.
List<Override> buildProfileOverrides() {
  return [
    profileCloudBackupMarkDirtyProvider.overrideWith(
      (ref) => () => ref.read(backupDirtyNotifierProvider).markDirty(),
    ),
    profileCloudBackupInitialSyncProvider.overrideWith((ref) {
      return () async {
        final result = await ref.read(cloudBackupManagerProvider).initialSync();
        return CloudSyncResult(
          switch (result.outcome) {
            InitialSyncOutcome.pulled => CloudSyncOutcome.pulled,
            InitialSyncOutcome.pushed => CloudSyncOutcome.pushed,
            InitialSyncOutcome.failed => CloudSyncOutcome.failed,
          },
          result.backup,
        );
      };
    }),
    profileTimetableStorageHookProvider.overrideWith((ref) {
      final storage = TimetableStorage();
      return ProfileTimetableStorageHook(
        readManualFirstWeekMonday: storage.readManualFirstWeekMonday,
        saveManualFirstWeekMonday: storage.saveManualFirstWeekMonday,
        resolveFirstWeekMonday: storage.resolveFirstWeekMonday,
        clearTimetableOnAutoSyncDisabled: () async {
          await storage.deleteTimetable();
          await storage.deleteMetadata();
          await storage.deleteCourseList();
          await storage.deleteRawCourseList();
        },
        downloadAndSaveTimetable: ({required String semester}) =>
            ref.read(timetableServiceProvider).downloadAndSaveTimetable(
                  semester: semester,
                  firstWeekMonday: null,
                ),
      );
    }),
    profileTimetableSubscriptionHookProvider.overrideWith((ref) {
      final service = TimetableSubscriptionService();
      return ProfileTimetableSubscriptionHook(
        setEnabled: service.setEnabled,
        getUuid: service.getUuid,
        resetUuid: service.resetUuid,
        buildSubscriptionUrl: TimetableSubscriptionService.buildSubscriptionUrl,
      );
    }),
    profileNotificationRescheduleHooksProvider.overrideWith((ref) {
      final reminderStorage = ref.read(courseReminderStorageProvider);
      return [
        // 1. 课程提醒
        (notificationService, settings) async {
          final liveOn =
              settings.courseLiveEnabled || settings.flymeLiveEnabled;
          if (liveOn) return;
          final storage = TimetableStorage();
          if (!await storage.hasLocalTimetable()) return;
          final List<CourseModel> courses = await storage.readCourseList();
          if (courses.isEmpty) return;
          final firstWeekMonday = await storage.resolveFirstWeekMonday();
          await notificationService.scheduleCourseReminders(
            courses,
            firstWeekMonday,
            settings.reminderMinutes,
            reminderStorage: reminderStorage,
          );
        },
        // 2. 考试提醒
        (notificationService, settings) async {
          final liveOn =
              settings.courseLiveEnabled || settings.flymeLiveEnabled;
          if (liveOn || settings.reminderMinutes <= 0) return;
          final exams = await ExamStorage().readExamList();
          if (exams.isEmpty) return;
          await notificationService.scheduleExamReminders(
            exams,
            settings.reminderMinutes,
          );
        },
        // 3. 作业提醒
        (notificationService, settings) async {
          if (settings.homeworkReminderHours <= 0) return;
          final liveOn =
              settings.courseLiveEnabled || settings.flymeLiveEnabled;
          final mode = settings.homeworkReminderMode;
          if (mode == HomeworkReminderMode.followCourse && liveOn) return;

          final homeworks = await HomeworkStorage().readHomeworkList();
          if (homeworks.isEmpty) return;
          final isRepeat = mode == HomeworkReminderMode.repeat;
          await notificationService.scheduleHomeworkReminders(
            homeworks,
            settings.homeworkReminderHours,
            repeatEnabled: isRepeat,
            repeatIntervalMinutes: settings.homeworkRepeatIntervalMinutes,
            remindAfterDue: isRepeat ? settings.homeworkRemindAfterDue : false,
            useCourseChannel: mode == HomeworkReminderMode.followCourse,
          );
        },
        // 4. 图书馆预约提醒
        (notificationService, settings) async {
          final liveOn =
              settings.courseLiveEnabled || settings.flymeLiveEnabled;
          if (liveOn) return;
          final reserves = await LibraryStorage.getCachedReserves();
          if (reserves.isEmpty) return;
          await notificationService.scheduleLibraryReminders(
            reserves,
            settings.libraryReminderMinutes,
          );
        },
      ];
    }),
    profileBackupExtraRefreshHooksProvider.overrideWith((ref) {
      return [
        (r, _) => r.read(homeworkProvider.notifier).reloadFromStorage(),
        (_, __) => CourseColorUtils.reload(),
        (r, _) => r.read(examProvider.notifier).reloadFromStorage(),
        (r, _) => r.read(electricityCacheProvider.notifier).refresh(),
        (r, _) => r.read(campusCardCacheProvider.notifier).refresh(),
        (r, _) => r.read(timetableStatusProvider.notifier).refresh(),
        (r, _) => r.read(timetableDisplaySettingsProvider.notifier).reload(),
        (r, _) => r.read(deepSeekConversationPrefsProvider.notifier).reload(),
      ];
    }),
    profileLoginSheetBuilderProvider.overrideWith(
      (ref) => (_) => const LoginScreen(),
    ),
  ];
}
