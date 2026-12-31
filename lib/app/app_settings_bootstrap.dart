import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/ai/ai_provider.dart';
import '../core/ai/ai_service.dart';
import '../core/contracts/backup_contracts.dart';
import '../core/services/app_settings_service.dart';
import '../core/services/home_widget_service.dart';
import '../core/services/live_scheduler.dart';
import 'mcp/tools/repair_tool.dart';
import 'services/home_widget_agenda_builder.dart';
import 'services/home_widget_balance_builder.dart';
import 'services/live_window_collector.dart';
import '../features/profile/providers/profile_hooks.dart';
import '../features/profile/providers/settings_provider.dart';
import '../features/timetable/services/timetable_storage.dart';
import '../features/timetable/utils/course_color_utils.dart';
import '../features/timetable/utils/date_calculator.dart';

/// Builds [AppSettingsHooks] for [appSettingsHooksProvider] so `core/` stays
/// decoupled from `features/`.
AppSettingsHooks buildAppSettingsHooks(Ref rootRef) {
  CourseColorUtils.onDirty =
      () => rootRef.read(backupDirtyNotifierProvider).markDirty();
  return AppSettingsHooks(
    setReminderMinutes: (Ref ref, int minutes) =>
        ref.read(settingsProvider.notifier).setReminderMinutes(minutes),
    setHomeworkReminderHours: (Ref ref, double hours) =>
        ref.read(settingsProvider.notifier).setHomeworkReminderHours(hours),
    setHomeworkReminderMode: (Ref ref, String mode) => ref
        .read(settingsProvider.notifier)
        .setHomeworkReminderMode(HomeworkReminderMode.resolve(
          storedMode: mode,
          legacyRepeatEnabled: mode == 'repeat',
        )),
    setHomeworkRepeatIntervalMinutes: (Ref ref, int minutes) => ref
        .read(settingsProvider.notifier)
        .setHomeworkRepeatIntervalMinutes(minutes),
    setHomeworkRemindAfterDue: (Ref ref, bool enabled) =>
        ref.read(settingsProvider.notifier).setHomeworkRemindAfterDue(enabled),
    setLibraryReminderMinutes: (Ref ref, int minutes) =>
        ref.read(settingsProvider.notifier).setLibraryReminderMinutes(minutes),
    setCourseLiveEnabled: (Ref ref, bool enabled) =>
        ref.read(settingsProvider.notifier).setCourseLiveEnabled(enabled),
    setFlymeLiveEnabled: (Ref ref, bool enabled) =>
        ref.read(settingsProvider.notifier).setFlymeLiveEnabled(enabled),
    setTimetableAutoSyncEnabled: (Ref ref, bool enabled) => ref
        .read(settingsProvider.notifier)
        .setTimetableAutoSyncEnabled(enabled),
    setTimetableShowEndTime: (Ref ref, bool enabled) =>
        ref.read(settingsProvider.notifier).setTimetableShowEndTime(enabled),
    setTimetableSubscriptionEnabled: (Ref ref, bool enabled) => ref
        .read(settingsProvider.notifier)
        .setTimetableSubscriptionEnabled(enabled),
    getTimetableSubscriptionUrl: (Ref ref) async {
      final hook = ref.read(profileTimetableSubscriptionHookProvider);
      final uuid = await hook.getUuid();
      if (uuid == null || uuid.isEmpty) return null;
      return hook.buildSubscriptionUrl(uuid);
    },
    setCloudBackupAutoSyncEnabled: (Ref ref, bool enabled) => ref
        .read(settingsProvider.notifier)
        .setCloudBackupAutoSyncEnabled(enabled),
    setManualFirstWeekMonday: (Ref ref, DateTime monday) =>
        ref.read(settingsProvider.notifier).setManualFirstWeekMonday(monday),
    readManualFirstWeekMonday: () =>
        TimetableStorage().readManualFirstWeekMonday(),
    saveManualFirstWeekMonday: (DateTime monday) =>
        TimetableStorage().saveManualFirstWeekMonday(monday),
    markCloudBackupDirty: () =>
        rootRef.read(backupDirtyNotifierProvider).markDirty(),
  );
}

/// Wires startup-only feature callbacks into core services.
void bootstrapAppSettings() {

  AiAssistantService.currentWeekResolver = (DateTime now) async {
    final metadata = await TimetableStorage().readMetadata();
    final rawMonday = metadata?['firstWeekMonday'];
    if (rawMonday is! String) return null;
    final firstWeekMonday = DateTime.parse(rawMonday);
    return DateCalculator.getCurrentWeekNumber(firstWeekMonday, now);
  };

  LiveScheduler.windowCollector = collectLiveWindows;
  HomeWidgetService.agendaDataBuilder = HomeWidgetAgendaBuilder.buildAgendaData;
  HomeWidgetService.weekDataBuilder = HomeWidgetAgendaBuilder.buildWeekData;
  HomeWidgetService.balanceDataBuilder =
      HomeWidgetBalanceBuilder.buildBalanceData;
  AiAssistantNotifier.onImageAttached = (String path) {
    RepairSubmitTool.lastChatImagePath = path;
  };
}
