part of 'app_settings_service.dart';

Future<Map<String, dynamic>> _readAppSettingsSnapshot({
  required LocalKeyValueStore prefs,
  required SecureStorageHelper secure,
  required AppSettingsHooks hooks,
  required AppSettingsActions? actions,
}) async {
  final courseReminder = (await prefs.getInt('course_reminder_minutes')) ?? 0;
  final hwReminder = (await prefs.getDouble('homework_reminder_hours')) ?? 0.0;
  final hwRepeatEnabled =
      (await prefs.getBool(AppSettingsService.homeworkRepeatEnabledKey)) ??
          false;
  final storedHwMode =
      await prefs.getString(AppSettingsService.homeworkReminderModeKey);
  final hwReminderMode =
      AppSettingsService.validHomeworkReminderModes.contains(storedHwMode)
          ? storedHwMode!
          : (hwRepeatEnabled ? 'repeat' : 'follow_course');
  final hwRepeatInterval =
      (await prefs.getInt(AppSettingsService.homeworkRepeatIntervalKey)) ?? 60;
  final hwRemindAfterDue =
      (await prefs.getBool(AppSettingsService.homeworkRemindAfterDueKey)) ??
          false;
  final libReminder = (await prefs.getInt('library_reminder_minutes')) ?? 0;
  final courseLive = (await prefs.getBool('course_live_enabled')) ?? false;
  final flymeLive = (await prefs.getBool('flyme_live_enabled')) ?? false;
  final timetableSync =
      (await prefs.getBool(AppSettingsService.timetableAutoSyncKey)) ?? true;
  final timetableShowEndTime =
      (await prefs.getBool(AppSettingsService.timetableShowEndTimeKey)) ??
          false;
  final timetableSubEnabled = (await prefs
          .getBool(AppSettingsService.timetableSubscriptionEnabledKey)) ??
      false;
  String? timetableSubUrl;
  if (timetableSubEnabled && actions?.getTimetableSubscriptionUrl != null) {
    try {
      timetableSubUrl = await actions!.getTimetableSubscriptionUrl!();
    } catch (_) {}
  }
  final cloudBackupSync =
      (await prefs.getBool(AppSettingsService.cloudBackupAutoSyncKey)) ?? false;
  final manualMonday = await _readManualFirstWeekMonday(prefs, hooks);
  final rawProxyMode =
      await prefs.getString(CampusProxyModeNotifier.storageKey);
  final campusProxyMode =
      CampusProxyMode.fromStorage(rawProxyMode).storageValue;
  final analyticsEnabled =
      (await prefs.getBool(AnalyticsService.enabledKey)) ?? false;
  final langCode =
      (await prefs.getString(LocaleNotifier.localeKey)) ?? 'system';

  String? aiApiUrl;
  String? aiModel;
  bool hasCustomApiKey = false;
  try {
    aiApiUrl = await secure.getAiApiUrl();
    aiModel = await secure.getAiModel();
    final key = await secure.getAiApiKey();
    hasCustomApiKey = key != null && key.trim().isNotEmpty;
  } catch (_) {}

  return {
    'notifications': {
      'course_reminder_minutes': courseReminder,
      'homework_reminder_hours': hwReminder,
      'homework_reminder_mode': hwReminderMode,
      'homework_repeat_interval_minutes': hwRepeatInterval,
      'homework_remind_after_due': hwRemindAfterDue,
      'library_reminder_minutes': libReminder,
      'course_live_enabled': courseLive,
      'flyme_live_enabled': flymeLive,
    },
    'timetable': {
      'timetable_auto_sync': timetableSync,
      'timetable_show_end_time': timetableShowEndTime,
      'timetable_subscription_enabled': timetableSubEnabled,
      'timetable_subscription_url': timetableSubUrl,
      'manual_first_week_monday':
          manualMonday?.toIso8601String().split('T').first,
    },
    'sync': {
      'cloud_backup_auto_sync': cloudBackupSync,
    },
    'network': {
      'campus_proxy_mode': campusProxyMode,
    },
    'privacy': {
      'analytics_enabled': analyticsEnabled,
    },
    'language': {
      'code': langCode,
    },
    'ai': {
      'api_url': (aiApiUrl != null && aiApiUrl.isNotEmpty)
          ? aiApiUrl
          : '（跟随默认系统 Worker）',
      'model': (aiModel != null && aiModel.isNotEmpty) ? aiModel : '（跟随默认）',
      'has_custom_api_key': hasCustomApiKey,
    },
  };
}

Future<DateTime?> _readManualFirstWeekMonday(
  LocalKeyValueStore prefs,
  AppSettingsHooks hooks,
) async {
  if (hooks.readManualFirstWeekMonday != null) {
    return hooks.readManualFirstWeekMonday!();
  }
  try {
    final raw = await prefs.getString(AppSettingsService.manualFirstWeekMondayKey);
    if (raw == null) return null;
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  } catch (_) {
    return null;
  }
}

int _snapToNearestInt(int value, List<int> validValues) {
  if (validValues.contains(value)) return value;
  int closest = validValues.first;
  int minDiff = (value - closest).abs();
  for (final v in validValues) {
    final diff = (value - v).abs();
    if (diff < minDiff) {
      minDiff = diff;
      closest = v;
    }
  }
  return closest;
}

double _snapToNearestDouble(double value, List<double> validValues) {
  if (validValues.contains(value)) return value;
  double closest = validValues.first;
  double minDiff = (value - closest).abs();
  for (final v in validValues) {
    final diff = (value - v).abs();
    if (diff < minDiff) {
      minDiff = diff;
      closest = v;
    }
  }
  return closest;
}

String? _normalizeHomeworkReminderMode(String input) {
  final lower = input.trim().toLowerCase();
  switch (lower) {
    case 'follow_course':
    case 'followcourse':
    case '跟随上课':
    case '跟课':
      return 'follow_course';
    case 'repeat':
    case '持续提醒':
    case '重复提醒':
    case '重复':
      return 'repeat';
    case 'once':
    case '仅通知一次':
    case '仅一次':
    case '单次':
      return 'once';
    default:
      return null;
  }
}

String _homeworkModeLabel(String mode) => switch (mode) {
      'follow_course' => '跟随上课时间 (follow_course)',
      'repeat' => '持续重复提醒 (repeat)',
      'once' => '仅通知一次 (once)',
      _ => mode,
    };

String? _normalizeCampusProxyMode(String input) {
  final lower = input.trim().toLowerCase();
  switch (lower) {
    case 'auto':
    case '自动':
    case '自动切换':
      return 'auto';
    case 'direct':
    case '直连':
    case '校园网直连':
      return 'direct';
    case 'webvpn':
    case 'vpn':
    case '校外':
    case 'webvpn代理':
      return 'webvpn';
    default:
      return null;
  }
}

String _campusProxyModeLabel(String mode) => switch (mode) {
      'auto' => '自动 (auto)',
      'direct' => '直连 (direct)',
      'webvpn' => 'WebVPN (webvpn)',
      _ => mode,
    };

String? _normalizeLanguageCode(String input) {
  final lower = input.trim().toLowerCase();
  switch (lower) {
    case 'system':
    case '跟随系统':
    case '跟隨系統':
    case '系统默认':
    case '系統默認':
    case 'follow system':
      return 'system';
    case 'zh':
    case 'zh-cn':
    case 'zh_cn':
    case '中文':
    case '简体':
    case '简体中文':
    case 'chinese':
    case 'simplified chinese':
      return 'zh';
    case 'zh_hk':
    case 'zh-hk':
    case '香港繁体':
    case '繁体中文（中国香港）':
    case '繁體中文（中國香港）':
      return 'zh_HK';
    case 'zh_tw':
    case 'zh-tw':
    case '繁体':
    case '繁体中文':
    case '繁體中文':
    case 'traditional chinese':
      return 'zh_TW';
    case 'zh_hefei':
    case '合肥':
    case '合肥话':
      return 'zh_hefei';
    case 'en':
    case '英文':
    case '英语':
    case 'english':
      return 'en';
    case 'ja':
    case '日语':
    case '日文':
    case 'japanese':
      return 'ja';
    case 'es':
    case '西语':
    case '西班牙语':
    case 'spanish':
      return 'es';
    case 'fr':
    case '法语':
    case 'french':
      return 'fr';
    case 'pt':
    case '葡语':
    case '葡萄牙语':
    case 'portuguese':
      return 'pt';
    case 'ru':
    case '俄语':
    case 'russian':
      return 'ru';
    case 'yue':
    case '粤语':
    case '广州话':
    case '广东话':
    case 'cantonese':
      return 'yue';
    case 'wuu':
    case '吴语':
    case '苏州话':
    case '上海话':
      return 'wuu';
    case 'hsn':
    case '湘语':
    case '长沙话':
    case '湖南话':
      return 'hsn';
    case 'gan':
    case '赣语':
    case '南昌话':
    case '江西话':
      return 'gan';
    default:
      final trimmed = input.trim();
      if (LocaleNotifier.supportedLanguages.any((o) => o.code == trimmed)) {
        return trimmed;
      }
      return null;
  }
}
