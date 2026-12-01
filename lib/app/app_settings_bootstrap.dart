import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/ai/ai_provider.dart';
import '../core/ai/ai_service.dart';
import '../core/contracts/backup_contracts.dart';
import '../core/services/app_settings_service.dart';
import '../core/services/home_widget_service.dart';
import '../core/services/live_scheduler.dart';
import 'app_provider_overrides.dart';
import 'mcp/tools/repair_tool.dart';
import 'services/home_widget_agenda_builder.dart';
import 'services/live_window_collector.dart';
import '../features/auth/services/http_login_service.dart';
import '../features/cloudisk/services/cloud_backup_manager.dart';
import '../features/profile/providers/settings_provider.dart';
import '../features/timetable/services/timetable_storage.dart';
import '../features/timetable/utils/date_calculator.dart';

/// Wires feature-layer settings, timetable storage, and cloud backup hooks
/// into [AppSettingsRegistry] and [CloudBackupRegistry] so `core/` stays
/// decoupled from `features/`.
void bootstrapAppSettings() {
  CloudBackupManager.configure(
    onRelogin: (username, password) async {
      final result = await HttpLoginService().login(username, password);
      return result.cookies;
    },
    serializer: const AppCloudBackupSerializer(),
  );
  CloudBackupRegistry.instance.configure(const AppCloudBackupHook());

  AppSettingsRegistry.instance.configure(
    AppSettingsHooks(
      setReminderMinutes: (Ref ref, int minutes) =>
          ref.read(settingsProvider.notifier).setReminderMinutes(minutes),
      setHomeworkReminderHours: (Ref ref, double hours) =>
          ref.read(settingsProvider.notifier).setHomeworkReminderHours(hours),
      setLibraryReminderMinutes: (Ref ref, int minutes) =>
          ref.read(settingsProvider.notifier).setLibraryReminderMinutes(minutes),
      setCourseLiveEnabled: (Ref ref, bool enabled) =>
          ref.read(settingsProvider.notifier).setCourseLiveEnabled(enabled),
      setFlymeLiveEnabled: (Ref ref, bool enabled) =>
          ref.read(settingsProvider.notifier).setFlymeLiveEnabled(enabled),
      setTimetableAutoSyncEnabled: (Ref ref, bool enabled) => ref
          .read(settingsProvider.notifier)
          .setTimetableAutoSyncEnabled(enabled),
      setCloudBackupAutoSyncEnabled: (Ref ref, bool enabled) => ref
          .read(settingsProvider.notifier)
          .setCloudBackupAutoSyncEnabled(enabled),
      setManualFirstWeekMonday: (Ref ref, DateTime monday) =>
          ref.read(settingsProvider.notifier).setManualFirstWeekMonday(monday),
      readManualFirstWeekMonday: () =>
          TimetableStorage().readManualFirstWeekMonday(),
      saveManualFirstWeekMonday: (DateTime monday) =>
          TimetableStorage().saveManualFirstWeekMonday(monday),
      markCloudBackupDirty: () => CloudBackupRegistry.instance.markDirty(),
    ),
  );

  AiAssistantService.currentWeekResolver = (DateTime now) async {
    final metadata = await TimetableStorage().readMetadata();
    final rawMonday = metadata?['firstWeekMonday'];
    if (rawMonday is! String) return null;
    final firstWeekMonday = DateTime.parse(rawMonday);
    return DateCalculator.getCurrentWeekNumber(firstWeekMonday, now);
  };

  LiveScheduler.windowCollector = collectLiveWindows;
  HomeWidgetService.agendaDataBuilder = HomeWidgetAgendaBuilder.buildAgendaData;
  AiAssistantNotifier.onImageAttached = (String path) {
    RepairSubmitTool.lastChatImagePath = path;
  };
}
