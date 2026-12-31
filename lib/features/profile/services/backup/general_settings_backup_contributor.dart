import 'dart:convert';

import 'backup_contributor.dart';
import 'backup_storage_utils.dart';

/// Exports and restores general user preferences (language, reminders,
/// live-activity toggles, and saved electricity rooms).
class GeneralSettingsBackupContributor extends BackupContributor {
  const GeneralSettingsBackupContributor();

  @override
  String get id => 'general_settings';

  @override
  Set<String> get knownSettingsKeys => const {
        'languageCode',
        'courseReminderMinutes',
        'homeworkReminderHours',
        'homeworkReminderMode',
        'homeworkRepeatEnabled',
        'homeworkRepeatIntervalMinutes',
        'homeworkRemindAfterDue',
        'libraryReminderMinutes',
        'courseLiveEnabled',
        'flymeLiveEnabled',
        'electricityRoom',
        'electricityRoom2',
      };

  @override
  Future<void> exportSettings(
    BackupContext context,
    Map<String, dynamic> settings,
  ) async {
    final prefs = context.prefs;
    settings['languageCode'] = prefs.getString('app_language_code');
    settings['courseReminderMinutes'] =
        prefs.getInt('course_reminder_minutes') ?? 0;
    settings['homeworkReminderHours'] =
        prefs.getDouble('homework_reminder_hours') ?? 0;
    final storedHwMode = prefs.getString('homework_reminder_mode');
    if (storedHwMode != null && storedHwMode.isNotEmpty) {
      settings['homeworkReminderMode'] = storedHwMode;
    }
    settings['homeworkRepeatEnabled'] =
        prefs.getBool('homework_repeat_enabled') ?? false;
    settings['homeworkRepeatIntervalMinutes'] =
        prefs.getInt('homework_repeat_interval_minutes') ?? 60;
    settings['homeworkRemindAfterDue'] =
        prefs.getBool('homework_remind_after_due') ?? false;
    settings['libraryReminderMinutes'] =
        prefs.getInt('library_reminder_minutes') ?? 0;
    settings['courseLiveEnabled'] =
        prefs.getBool('course_live_enabled') ?? false;
    settings['flymeLiveEnabled'] =
        prefs.getBool('flyme_live_enabled') ?? false;
    settings['electricityRoom'] = BackupStorageUtils.decodeJson(
        prefs.getString('saved_electricity_room'));
    settings['electricityRoom2'] = BackupStorageUtils.decodeJson(
        prefs.getString('saved_electricity_room_2'));
  }

  @override
  Future<void> importSettings(
    BackupContext context,
    Map<String, dynamic> settings,
  ) async {
    final prefs = context.prefs;

    if (settings.containsKey('languageCode')) {
      final lang = BackupStorageUtils.asStringOrNull(settings['languageCode']);
      if (lang != null && lang.isNotEmpty) {
        await prefs.setString('app_language_code', lang);
      }
    }

    await BackupStorageUtils.writeInt(
        prefs, 'course_reminder_minutes', settings, 'courseReminderMinutes');
    await BackupStorageUtils.writeDouble(
        prefs, 'homework_reminder_hours', settings, 'homeworkReminderHours');
    if (settings.containsKey('homeworkReminderMode')) {
      final mode =
          BackupStorageUtils.asStringOrNull(settings['homeworkReminderMode']);
      if (mode == 'follow_course' || mode == 'repeat' || mode == 'once') {
        await prefs.setString('homework_reminder_mode', mode!);
      }
    }
    await BackupStorageUtils.writeBool(
        prefs, 'homework_repeat_enabled', settings, 'homeworkRepeatEnabled');
    await BackupStorageUtils.writeInt(
        prefs,
        'homework_repeat_interval_minutes',
        settings,
        'homeworkRepeatIntervalMinutes');
    await BackupStorageUtils.writeBool(
        prefs, 'homework_remind_after_due', settings, 'homeworkRemindAfterDue');
    await BackupStorageUtils.writeInt(
        prefs, 'library_reminder_minutes', settings, 'libraryReminderMinutes');
    await BackupStorageUtils.writeBool(
        prefs, 'course_live_enabled', settings, 'courseLiveEnabled');
    await BackupStorageUtils.writeBool(
        prefs, 'flyme_live_enabled', settings, 'flymeLiveEnabled');

    await _importJsonObject(
        prefs, settings, 'electricityRoom', 'saved_electricity_room');
    await _importJsonObject(
        prefs, settings, 'electricityRoom2', 'saved_electricity_room_2');
  }

  Future<void> _importJsonObject(
    dynamic prefs,
    Map<String, dynamic> settings,
    String field,
    String prefKey,
  ) async {
    if (!settings.containsKey(field)) return;
    final v = settings[field];
    if (v != null) {
      await prefs.setString(prefKey, jsonEncode(v));
    }
  }
}
