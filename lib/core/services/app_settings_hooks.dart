part of 'app_settings_service.dart';

/// Feature-agnostic hooks injected into [appSettingsHooksProvider] at app startup.
class AppSettingsHooks {
  final Future<void> Function(Ref ref, int minutes)? setReminderMinutes;
  final Future<void> Function(Ref ref, double hours)? setHomeworkReminderHours;
  final Future<void> Function(Ref ref, String mode)? setHomeworkReminderMode;
  final Future<void> Function(Ref ref, int minutes)?
      setHomeworkRepeatIntervalMinutes;
  final Future<void> Function(Ref ref, bool enabled)? setHomeworkRemindAfterDue;
  final Future<void> Function(Ref ref, int minutes)? setLibraryReminderMinutes;
  final Future<void> Function(Ref ref, bool enabled)? setCourseLiveEnabled;
  final Future<void> Function(Ref ref, bool enabled)? setFlymeLiveEnabled;
  final Future<void> Function(Ref ref, bool enabled)?
      setTimetableAutoSyncEnabled;
  final Future<void> Function(Ref ref, bool enabled)? setTimetableShowEndTime;
  final Future<void> Function(Ref ref, bool enabled)?
      setTimetableSubscriptionEnabled;
  final Future<String?> Function(Ref ref)? getTimetableSubscriptionUrl;
  final Future<void> Function(Ref ref, bool enabled)?
      setCloudBackupAutoSyncEnabled;
  final Future<void> Function(Ref ref, DateTime monday)?
      setManualFirstWeekMonday;
  final Future<DateTime?> Function()? readManualFirstWeekMonday;
  final Future<void> Function(DateTime monday)? saveManualFirstWeekMonday;
  final void Function()? markCloudBackupDirty;

  const AppSettingsHooks({
    this.setReminderMinutes,
    this.setHomeworkReminderHours,
    this.setHomeworkReminderMode,
    this.setHomeworkRepeatIntervalMinutes,
    this.setHomeworkRemindAfterDue,
    this.setLibraryReminderMinutes,
    this.setCourseLiveEnabled,
    this.setFlymeLiveEnabled,
    this.setTimetableAutoSyncEnabled,
    this.setTimetableShowEndTime,
    this.setTimetableSubscriptionEnabled,
    this.getTimetableSubscriptionUrl,
    this.setCloudBackupAutoSyncEnabled,
    this.setManualFirstWeekMonday,
    this.readManualFirstWeekMonday,
    this.saveManualFirstWeekMonday,
    this.markCloudBackupDirty,
  });
}

/// Riverpod provider for [AppSettingsHooks], overridden in the root
/// [ProviderScope] (or per-container in tests).
final appSettingsHooksProvider = Provider<AppSettingsHooks>((ref) {
  return const AppSettingsHooks();
});

/// Bound action callbacks for [AppSettingsService] so it does not hold a [Ref].
class AppSettingsActions {
  final Future<void> Function(int minutes)? setReminderMinutes;
  final Future<void> Function(double hours)? setHomeworkReminderHours;
  final Future<void> Function(String mode)? setHomeworkReminderMode;
  final Future<void> Function(int minutes)? setHomeworkRepeatIntervalMinutes;
  final Future<void> Function(bool enabled)? setHomeworkRemindAfterDue;
  final Future<void> Function(int minutes)? setLibraryReminderMinutes;
  final Future<void> Function(bool enabled)? setCourseLiveEnabled;
  final Future<void> Function(bool enabled)? setFlymeLiveEnabled;
  final Future<void> Function(bool enabled)? setTimetableAutoSyncEnabled;
  final Future<void> Function(bool enabled)? setTimetableShowEndTime;
  final Future<void> Function(bool enabled)? setTimetableSubscriptionEnabled;
  final Future<String?> Function()? getTimetableSubscriptionUrl;
  final Future<void> Function(bool enabled)? setCloudBackupAutoSyncEnabled;
  final Future<void> Function(DateTime monday)? setManualFirstWeekMonday;
  final Future<void> Function(String mode)? setCampusProxyMode;
  final Future<void> Function(bool enabled)? setAnalyticsEnabled;
  final Future<void> Function(String code)? setLocaleByCode;
  final Future<void> Function(String url)? setAiApiUrl;
  final Future<void> Function(String model)? setAiModel;
  final Future<void> Function(String key)? setAiApiKey;
  final Future<void> Function()? resetAiToDefaults;

  const AppSettingsActions({
    this.setReminderMinutes,
    this.setHomeworkReminderHours,
    this.setHomeworkReminderMode,
    this.setHomeworkRepeatIntervalMinutes,
    this.setHomeworkRemindAfterDue,
    this.setLibraryReminderMinutes,
    this.setCourseLiveEnabled,
    this.setFlymeLiveEnabled,
    this.setTimetableAutoSyncEnabled,
    this.setTimetableShowEndTime,
    this.setTimetableSubscriptionEnabled,
    this.getTimetableSubscriptionUrl,
    this.setCloudBackupAutoSyncEnabled,
    this.setManualFirstWeekMonday,
    this.setCampusProxyMode,
    this.setAnalyticsEnabled,
    this.setLocaleByCode,
    this.setAiApiUrl,
    this.setAiModel,
    this.setAiApiKey,
    this.resetAiToDefaults,
  });

  factory AppSettingsActions.fromRef(Ref ref) {
    final hooks = ref.watch(appSettingsHooksProvider);
    return AppSettingsActions(
      setReminderMinutes: hooks.setReminderMinutes != null
          ? (minutes) => hooks.setReminderMinutes!(ref, minutes)
          : null,
      setHomeworkReminderHours: hooks.setHomeworkReminderHours != null
          ? (hours) => hooks.setHomeworkReminderHours!(ref, hours)
          : null,
      setHomeworkReminderMode: hooks.setHomeworkReminderMode != null
          ? (mode) => hooks.setHomeworkReminderMode!(ref, mode)
          : null,
      setHomeworkRepeatIntervalMinutes:
          hooks.setHomeworkRepeatIntervalMinutes != null
              ? (minutes) =>
                  hooks.setHomeworkRepeatIntervalMinutes!(ref, minutes)
              : null,
      setHomeworkRemindAfterDue: hooks.setHomeworkRemindAfterDue != null
          ? (enabled) => hooks.setHomeworkRemindAfterDue!(ref, enabled)
          : null,
      setLibraryReminderMinutes: hooks.setLibraryReminderMinutes != null
          ? (minutes) => hooks.setLibraryReminderMinutes!(ref, minutes)
          : null,
      setCourseLiveEnabled: hooks.setCourseLiveEnabled != null
          ? (enabled) => hooks.setCourseLiveEnabled!(ref, enabled)
          : null,
      setFlymeLiveEnabled: hooks.setFlymeLiveEnabled != null
          ? (enabled) => hooks.setFlymeLiveEnabled!(ref, enabled)
          : null,
      setTimetableAutoSyncEnabled: hooks.setTimetableAutoSyncEnabled != null
          ? (enabled) => hooks.setTimetableAutoSyncEnabled!(ref, enabled)
          : null,
      setTimetableShowEndTime: hooks.setTimetableShowEndTime != null
          ? (enabled) => hooks.setTimetableShowEndTime!(ref, enabled)
          : null,
      setTimetableSubscriptionEnabled:
          hooks.setTimetableSubscriptionEnabled != null
              ? (enabled) =>
                  hooks.setTimetableSubscriptionEnabled!(ref, enabled)
              : null,
      getTimetableSubscriptionUrl: hooks.getTimetableSubscriptionUrl != null
          ? () => hooks.getTimetableSubscriptionUrl!(ref)
          : null,
      setCloudBackupAutoSyncEnabled: hooks.setCloudBackupAutoSyncEnabled != null
          ? (enabled) => hooks.setCloudBackupAutoSyncEnabled!(ref, enabled)
          : null,
      setManualFirstWeekMonday: hooks.setManualFirstWeekMonday != null
          ? (monday) => hooks.setManualFirstWeekMonday!(ref, monday)
          : null,
      setCampusProxyMode: (mode) => ref
          .read(campusProxyModeProvider.notifier)
          .setMode(CampusProxyMode.fromStorage(mode)),
      setAnalyticsEnabled: (enabled) => AnalyticsService.setEnabled(enabled),
      setLocaleByCode: (code) =>
          ref.read(localeProvider.notifier).setLocaleByCode(code),
      setAiApiUrl: (url) =>
          ref.read(aiAssistantProvider.notifier).setApiUrl(url),
      setAiModel: (model) =>
          ref.read(aiAssistantProvider.notifier).setModel(model),
      setAiApiKey: (key) =>
          ref.read(aiAssistantProvider.notifier).setApiKey(key),
      resetAiToDefaults: () =>
          ref.read(aiAssistantProvider.notifier).resetToDefaults(),
    );
  }
}
