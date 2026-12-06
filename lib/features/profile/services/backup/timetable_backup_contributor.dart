import 'dart:convert';

import 'backup_contributor.dart';
import 'backup_storage_utils.dart';

/// Exports and restores timetable settings, calendar subscription, custom
/// course colors, and timetable local data files.
class TimetableBackupContributor extends BackupContributor {
  const TimetableBackupContributor();

  static const Set<String> knownSubscriptionKeys = {
    'enabled',
    'uuid',
  };

  @override
  String get id => 'timetable';

  @override
  Set<String> get knownSettingsKeys => const {
        'timetableAutoSyncEnabled',
        'timetableShowEndTime',
        'timetableSubscription',
        'manualFirstWeekMonday',
        'customCourseColors',
      };

  @override
  Set<String> get nestedUnknownSettingsKeys => const {'timetableSubscription'};

  @override
  Set<String> get knownLocalDataKeys => const {
        'timetableIcs',
        'timetableMeta',
        'courses',
        'rawCourses',
        'timetableRules',
        'courseReminderRules',
      };

  @override
  Future<void> exportSettings(
    BackupContext context,
    Map<String, dynamic> settings,
  ) async {
    final prefs = context.prefs;
    settings['timetableAutoSyncEnabled'] =
        prefs.getBool('timetable_auto_sync_enabled') ?? true;
    settings['timetableShowEndTime'] =
        prefs.getBool('timetable_show_end_time') ?? false;
    settings['timetableSubscription'] = {
      'enabled': prefs.getBool('timetable_subscription_enabled') ?? false,
      'uuid': prefs.getString('timetable_subscription_uuid'),
    };
    settings['manualFirstWeekMonday'] =
        prefs.getString('timetable_first_week_monday_manual');
    settings['customCourseColors'] =
        BackupStorageUtils.decodeJson(prefs.getString('custom_course_colors'));
  }

  @override
  Future<void> exportLocalData(
    BackupContext context,
    Map<String, dynamic> localData,
  ) async {
    localData['timetableIcs'] =
        await BackupStorageUtils.readDocFileText('current_timetable.ics');
    localData['timetableMeta'] =
        await BackupStorageUtils.readDocFileJson('timetable_meta.json');
    localData['courses'] =
        await BackupStorageUtils.readDocFileJson('courses.json');
    localData['rawCourses'] =
        await BackupStorageUtils.readDocFileJson('raw_courses.json');
    localData['timetableRules'] =
        await BackupStorageUtils.readDocFileJson('timetable_rules.json');
    localData['courseReminderRules'] =
        await BackupStorageUtils.readDocFileJson('course_reminder_rules.json');
  }

  @override
  Future<void> importSettings(
    BackupContext context,
    Map<String, dynamic> settings,
  ) async {
    final prefs = context.prefs;

    await BackupStorageUtils.writeBool(prefs, 'timetable_auto_sync_enabled',
        settings, 'timetableAutoSyncEnabled');
    await BackupStorageUtils.writeBool(
        prefs, 'timetable_show_end_time', settings, 'timetableShowEndTime');

    if (settings.containsKey('manualFirstWeekMonday')) {
      final v =
          BackupStorageUtils.asStringOrNull(settings['manualFirstWeekMonday']);
      if (v != null && v.isNotEmpty) {
        await prefs.setString('timetable_first_week_monday_manual', v);
      }
    }

    if (settings.containsKey('customCourseColors')) {
      final cloudColors = settings['customCourseColors'];
      if (cloudColors is Map) {
        final localRaw = prefs.getString('custom_course_colors');
        final localMap = <String, dynamic>{};
        if (localRaw != null && localRaw.isNotEmpty) {
          try {
            final decoded = jsonDecode(localRaw);
            if (decoded is Map) {
              localMap.addAll(Map<String, dynamic>.from(decoded));
            }
          } catch (_) {}
        }
        for (final entry in cloudColors.entries) {
          localMap[entry.key.toString()] = entry.value;
        }
        await prefs.setString('custom_course_colors', jsonEncode(localMap));
      }
    }

    if (settings.containsKey('timetableSubscription')) {
      final sub = settings['timetableSubscription'];
      if (sub is Map) {
        if (sub.containsKey('enabled') && sub['enabled'] is bool) {
          await prefs.setBool(
              'timetable_subscription_enabled', sub['enabled'] as bool);
        }
        if (sub.containsKey('uuid') && sub['uuid'] != null) {
          await prefs.setString(
              'timetable_subscription_uuid', sub['uuid'].toString());
        }
      }
    }
  }

  @override
  Future<void> importLocalData(
    BackupContext context,
    Map<String, dynamic> localData,
  ) async {
    await BackupStorageUtils.writeDocFile(
        'current_timetable.ics', localData, 'timetableIcs');
    await BackupStorageUtils.writeDocFile(
        'timetable_meta.json', localData, 'timetableMeta');
    await BackupStorageUtils.writeDocFile(
        'courses.json', localData, 'courses');
    await BackupStorageUtils.writeDocFile(
        'raw_courses.json', localData, 'rawCourses');
    await BackupStorageUtils.writeDocFile(
        'timetable_rules.json', localData, 'timetableRules');
    await BackupStorageUtils.writeDocFile(
        'course_reminder_rules.json', localData, 'courseReminderRules');
  }

  @override
  void extractUnknownSettings(
    Map<dynamic, dynamic> rawSettings,
    Map<String, dynamic> unknownSettings,
  ) {
    BackupStorageUtils.extractNestedUnknownKeys(
      parent: rawSettings,
      key: 'timetableSubscription',
      knownKeys: knownSubscriptionKeys,
      target: unknownSettings,
    );
  }

  @override
  void mergeUnknownSettings(
    Map<String, dynamic> baseSettings,
    Map<dynamic, dynamic> unknownSettings,
  ) {
    BackupStorageUtils.mergeNestedUnknownKeys(
      baseParent: baseSettings,
      unknownParent: unknownSettings,
      key: 'timetableSubscription',
    );
  }
}
