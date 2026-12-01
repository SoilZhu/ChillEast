import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/services/app_settings_service.dart';
import '../features/cloudisk/services/cloud_backup_manager.dart';
import '../features/profile/providers/settings_provider.dart';
import '../features/timetable/services/timetable_storage.dart';

/// Wires feature-layer settings, timetable storage, and cloud backup hooks
/// into [AppSettingsRegistry] so `core/services/app_settings_service.dart`
/// stays decoupled from `features/`.
void bootstrapAppSettings() {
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
      markCloudBackupDirty: () => CloudBackupManager.instance.markDirty(),
    ),
  );
}
