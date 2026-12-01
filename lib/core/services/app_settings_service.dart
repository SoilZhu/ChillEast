import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../ai/ai_provider.dart';
import '../state/locale_provider.dart';
import '../utils/secure_storage_helper.dart';

/// Feature-agnostic hooks injected at app startup via [AppSettingsRegistry].
class AppSettingsHooks {
  final Future<void> Function(Ref ref, int minutes)? setReminderMinutes;
  final Future<void> Function(Ref ref, double hours)? setHomeworkReminderHours;
  final Future<void> Function(Ref ref, int minutes)? setLibraryReminderMinutes;
  final Future<void> Function(Ref ref, bool enabled)? setCourseLiveEnabled;
  final Future<void> Function(Ref ref, bool enabled)? setFlymeLiveEnabled;
  final Future<void> Function(Ref ref, bool enabled)?
      setTimetableAutoSyncEnabled;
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
    this.setLibraryReminderMinutes,
    this.setCourseLiveEnabled,
    this.setFlymeLiveEnabled,
    this.setTimetableAutoSyncEnabled,
    this.setCloudBackupAutoSyncEnabled,
    this.setManualFirstWeekMonday,
    this.readManualFirstWeekMonday,
    this.saveManualFirstWeekMonday,
    this.markCloudBackupDirty,
  });
}

/// Global registry decoupling [AppSettingsService] from feature modules.
class AppSettingsRegistry {
  AppSettingsRegistry._();

  static final AppSettingsRegistry instance = AppSettingsRegistry._();

  AppSettingsHooks _hooks = const AppSettingsHooks();

  AppSettingsHooks get hooks => _hooks;

  /// Registers feature-layer implementations during app or test startup.
  void configure(AppSettingsHooks hooks) {
    _hooks = hooks;
  }

  /// Restores safe default behavior (primarily for isolated unit tests).
  void reset() {
    _hooks = const AppSettingsHooks();
  }

  /// Notifies the cloud backup manager (if wired) that local settings changed.
  void notifyCloudBackupDirty() {
    _hooks.markCloudBackupDirty?.call();
  }
}

/// Bound action callbacks for [AppSettingsService] so it does not hold a [Ref].
class AppSettingsActions {
  final Future<void> Function(int minutes)? setReminderMinutes;
  final Future<void> Function(double hours)? setHomeworkReminderHours;
  final Future<void> Function(int minutes)? setLibraryReminderMinutes;
  final Future<void> Function(bool enabled)? setCourseLiveEnabled;
  final Future<void> Function(bool enabled)? setFlymeLiveEnabled;
  final Future<void> Function(bool enabled)? setTimetableAutoSyncEnabled;
  final Future<void> Function(bool enabled)? setCloudBackupAutoSyncEnabled;
  final Future<void> Function(DateTime monday)? setManualFirstWeekMonday;
  final Future<void> Function(String code)? setLocaleByCode;
  final Future<void> Function(String url)? setAiApiUrl;
  final Future<void> Function(String model)? setAiModel;
  final Future<void> Function(String key)? setAiApiKey;
  final Future<void> Function()? resetAiToDefaults;

  const AppSettingsActions({
    this.setReminderMinutes,
    this.setHomeworkReminderHours,
    this.setLibraryReminderMinutes,
    this.setCourseLiveEnabled,
    this.setFlymeLiveEnabled,
    this.setTimetableAutoSyncEnabled,
    this.setCloudBackupAutoSyncEnabled,
    this.setManualFirstWeekMonday,
    this.setLocaleByCode,
    this.setAiApiUrl,
    this.setAiModel,
    this.setAiApiKey,
    this.resetAiToDefaults,
  });

  factory AppSettingsActions.fromRef(Ref ref) {
    final hooks = AppSettingsRegistry.instance.hooks;
    return AppSettingsActions(
      setReminderMinutes: hooks.setReminderMinutes != null
          ? (minutes) => hooks.setReminderMinutes!(ref, minutes)
          : null,
      setHomeworkReminderHours: hooks.setHomeworkReminderHours != null
          ? (hours) => hooks.setHomeworkReminderHours!(ref, hours)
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
      setCloudBackupAutoSyncEnabled: hooks.setCloudBackupAutoSyncEnabled != null
          ? (enabled) => hooks.setCloudBackupAutoSyncEnabled!(ref, enabled)
          : null,
      setManualFirstWeekMonday: hooks.setManualFirstWeekMonday != null
          ? (monday) => hooks.setManualFirstWeekMonday!(ref, monday)
          : null,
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

final appSettingsServiceProvider = Provider<AppSettingsService>((ref) {
  return AppSettingsService(
    secureStorage: ref.watch(secureStorageHelperProvider),
    actions: AppSettingsActions.fromRef(ref),
  );
});

/// 应用全局设置读取与管理服务
class AppSettingsService {
  final SecureStorageHelper _secureStorage;
  final AppSettingsActions? _actions;

  AppSettingsService({
    required SecureStorageHelper secureStorage,
    AppSettingsActions? actions,
  })  : _secureStorage = secureStorage,
        _actions = actions;

  SecureStorageHelper get _secure => _secureStorage;

  static const String timetableAutoSyncKey = 'timetable_auto_sync_enabled';
  static const String cloudBackupAutoSyncKey = 'cloud_backup_auto_sync';
  static const String manualFirstWeekMondayKey =
      'timetable_first_week_monday_manual';

  static const List<int> validCourseReminderMinutes = [
    0,
    5,
    10,
    20,
    30,
    40,
    50,
    60,
  ];

  static const List<double> validHomeworkReminderHours = [
    0.0,
    0.5,
    1.0,
    2.0,
    6.0,
    12.0,
    24.0,
    48.0,
  ];

  static const List<int> validLibraryReminderMinutes = [
    0,
    5,
    10,
    20,
    30,
    40,
    50,
    60,
  ];

  /// 获取当前所有设置项
  Future<Map<String, dynamic>> getSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final secure = _secure;
    final hooks = AppSettingsRegistry.instance.hooks;

    final courseReminder = prefs.getInt('course_reminder_minutes') ?? 0;
    final hwReminder = prefs.getDouble('homework_reminder_hours') ?? 0.0;
    final libReminder = prefs.getInt('library_reminder_minutes') ?? 0;
    final courseLive = prefs.getBool('course_live_enabled') ?? false;
    final flymeLive = prefs.getBool('flyme_live_enabled') ?? false;
    final timetableSync = prefs.getBool(timetableAutoSyncKey) ?? true;
    final cloudBackupSync = prefs.getBool(cloudBackupAutoSyncKey) ?? false;
    final manualMonday = await _readManualFirstWeekMonday(prefs, hooks);
    final langCode = prefs.getString(LocaleNotifier.localeKey) ?? 'system';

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
        'library_reminder_minutes': libReminder,
        'course_live_enabled': courseLive,
        'flyme_live_enabled': flymeLive,
      },
      'timetable': {
        'timetable_auto_sync': timetableSync,
        'manual_first_week_monday':
            manualMonday?.toIso8601String().split('T').first,
      },
      'sync': {
        'cloud_backup_auto_sync': cloudBackupSync,
      },
      'language': {
        'code': langCode,
      },
      'ai': {
        'api_url': (aiApiUrl != null && aiApiUrl.isNotEmpty)
            ? aiApiUrl
            : '（跟随默认系统 Worker）',
        'model': (aiModel != null && aiModel.isNotEmpty)
            ? aiModel
            : '（跟随默认）',
        'has_custom_api_key': hasCustomApiKey,
      },
    };
  }

  /// 更新设置项
  Future<Map<String, dynamic>> updateSettings(
    Map<String, dynamic> updates,
  ) async {
    final updatedEntries = <String, dynamic>{};
    final notices = <String>[];
    final prefs = await SharedPreferences.getInstance();
    final actions = _actions;
    final hooks = AppSettingsRegistry.instance.hooks;

    // 1. 课程提前提醒分钟数
    if (updates.containsKey('course_reminder_minutes')) {
      final raw = updates['course_reminder_minutes'];
      if (raw is num) {
        final snapped = _snapToNearestInt(raw.toInt(), validCourseReminderMinutes);
        if (actions?.setReminderMinutes != null) {
          await actions!.setReminderMinutes!(snapped);
        } else {
          await prefs.setInt('course_reminder_minutes', snapped);
        }
        updatedEntries['course_reminder_minutes'] = snapped;
        if (snapped != raw.toInt()) {
          notices.add('课程提前提醒已校准为最接近的可选值: ${snapped}分钟');
        } else {
          notices.add('课程提前提醒已设置为: ${snapped == 0 ? "不提醒" : "$snapped分钟"}');
        }
      }
    }

    // 2. 作业提前提醒小时数
    if (updates.containsKey('homework_reminder_hours')) {
      final raw = updates['homework_reminder_hours'];
      if (raw is num) {
        final snapped = _snapToNearestDouble(
          raw.toDouble(),
          validHomeworkReminderHours,
        );
        if (actions?.setHomeworkReminderHours != null) {
          await actions!.setHomeworkReminderHours!(snapped);
        } else {
          await prefs.setDouble('homework_reminder_hours', snapped);
        }
        updatedEntries['homework_reminder_hours'] = snapped;
        if (snapped != raw.toDouble()) {
          notices.add('作业提前提醒已校准为最接近的可选值: ${snapped}小时');
        } else {
          notices.add('作业提前提醒已设置为: ${snapped == 0 ? "不提醒" : "$snapped小时"}');
        }
      }
    }

    // 3. 图书馆座位提前提醒分钟数
    if (updates.containsKey('library_reminder_minutes')) {
      final raw = updates['library_reminder_minutes'];
      if (raw is num) {
        final snapped =
            _snapToNearestInt(raw.toInt(), validLibraryReminderMinutes);
        if (actions?.setLibraryReminderMinutes != null) {
          await actions!.setLibraryReminderMinutes!(snapped);
        } else {
          await prefs.setInt('library_reminder_minutes', snapped);
        }
        updatedEntries['library_reminder_minutes'] = snapped;
        if (snapped != raw.toInt()) {
          notices.add('图书馆座位提前提醒已校准为: ${snapped}分钟');
        } else {
          notices.add('图书馆座位提前提醒已设置为: ${snapped == 0 ? "不提醒" : "$snapped分钟"}');
        }
      }
    }

    // 4. Android 实时活动 (Live Updates)
    if (updates.containsKey('course_live_enabled')) {
      final raw = updates['course_live_enabled'];
      if (raw is bool) {
        if (actions?.setCourseLiveEnabled != null) {
          await actions!.setCourseLiveEnabled!(raw);
        } else {
          await prefs.setBool('course_live_enabled', raw);
          if (raw) await prefs.setBool('flyme_live_enabled', false);
        }
        updatedEntries['course_live_enabled'] = raw;
        notices.add('Android 实时活动 (Live Updates) 已${raw ? "开启" : "关闭"}');
      }
    }

    // 5. Flyme 实况通知
    if (updates.containsKey('flyme_live_enabled')) {
      final raw = updates['flyme_live_enabled'];
      if (raw is bool) {
        if (actions?.setFlymeLiveEnabled != null) {
          await actions!.setFlymeLiveEnabled!(raw);
        } else {
          await prefs.setBool('flyme_live_enabled', raw);
          if (raw) await prefs.setBool('course_live_enabled', false);
        }
        updatedEntries['flyme_live_enabled'] = raw;
        notices.add('Flyme 12+ 实况通知已${raw ? "开启" : "关闭"}');
      }
    }

    // 6. 课表自动同步开关
    if (updates.containsKey('timetable_auto_sync') ||
        updates.containsKey('timetable_auto_sync_enabled')) {
      final raw = updates['timetable_auto_sync'] ??
          updates['timetable_auto_sync_enabled'];
      if (raw is bool) {
        if (actions?.setTimetableAutoSyncEnabled != null) {
          await actions!.setTimetableAutoSyncEnabled!(raw);
        } else {
          await prefs.setBool(timetableAutoSyncKey, raw);
        }
        updatedEntries['timetable_auto_sync'] = raw;
        notices.add('课表自动同步已${raw ? "开启" : "关闭"}');
      }
    }

    // 7. 云备份自动同步开关
    if (updates.containsKey('cloud_backup_auto_sync') ||
        updates.containsKey('cloud_backup_auto_sync_enabled')) {
      final raw = updates['cloud_backup_auto_sync'] ??
          updates['cloud_backup_auto_sync_enabled'];
      if (raw is bool) {
        if (actions?.setCloudBackupAutoSyncEnabled != null) {
          await actions!.setCloudBackupAutoSyncEnabled!(raw);
        } else {
          await prefs.setBool(cloudBackupAutoSyncKey, raw);
        }
        updatedEntries['cloud_backup_auto_sync'] = raw;
        notices.add('数据自动同步云端备份已${raw ? "开启" : "关闭"}');
      }
    }

    // 8. 手动指定本学期第一周周一
    if (updates.containsKey('manual_first_week_monday')) {
      final raw = updates['manual_first_week_monday']?.toString().trim();
      if (raw != null && raw.isNotEmpty) {
        final parsed = DateTime.tryParse(raw);
        if (parsed == null) {
          throw FormatException('无法解析开学第一周周一日期: "$raw"，请使用 YYYY-MM-DD 格式');
        }
        // 自动校准到周一
        final monday = parsed.subtract(Duration(days: parsed.weekday - 1));
        final mondayDateOnly = DateTime(monday.year, monday.month, monday.day);
        if (actions?.setManualFirstWeekMonday != null) {
          await actions!.setManualFirstWeekMonday!(mondayDateOnly);
        } else if (hooks.saveManualFirstWeekMonday != null) {
          await hooks.saveManualFirstWeekMonday!(mondayDateOnly);
        } else {
          await prefs.setString(
            manualFirstWeekMondayKey,
            mondayDateOnly.toIso8601String(),
          );
        }
        final isoStr = mondayDateOnly.toIso8601String().split('T').first;
        updatedEntries['manual_first_week_monday'] = isoStr;
        if (parsed.weekday != 1) {
          notices.add('开学日期已自动校准为当周周一 ($isoStr)');
        } else {
          notices.add('本学期第一周周一已设置为: $isoStr');
        }
      }
    }

    // 9. 界面语言
    if (updates.containsKey('language')) {
      final raw = updates['language']?.toString().trim();
      if (raw != null && raw.isNotEmpty) {
        final code = _normalizeLanguageCode(raw);
        if (code != null) {
          if (actions?.setLocaleByCode != null) {
            await actions!.setLocaleByCode!(code);
          } else {
            await prefs.setString(LocaleNotifier.localeKey, code);
          }
          updatedEntries['language'] = code;
          notices.add('应用语言已设置为: $code');
        } else {
          notices.add('不支持的语言代码: $raw');
        }
      }
    }

    // 10. AI 接口端点
    if (updates.containsKey('ai_api_url')) {
      final raw = updates['ai_api_url']?.toString().trim() ?? '';
      if (actions?.setAiApiUrl != null) {
        await actions!.setAiApiUrl!(raw);
      } else {
        final secure = _secure;
        raw.isNotEmpty
            ? await secure.saveAiApiUrl(raw)
            : await secure.clearAiApiUrl();
      }
      updatedEntries['ai_api_url'] =
          raw.isNotEmpty ? raw : '（已恢复默认 Worker 中转）';
      notices.add('AI 接口端点已更新');
    }

    // 11. AI 模型名称
    if (updates.containsKey('ai_model')) {
      final raw = updates['ai_model']?.toString().trim() ?? '';
      if (actions?.setAiModel != null) {
        await actions!.setAiModel!(raw);
      } else {
        final secure = _secure;
        raw.isNotEmpty
            ? await secure.saveAiModel(raw)
            : await secure.clearAiModel();
      }
      updatedEntries['ai_model'] =
          raw.isNotEmpty ? raw : '（已恢复默认模型）';
      notices.add('AI 模型名称已更新');
    }

    // 12. AI API Key
    if (updates.containsKey('ai_api_key')) {
      final raw = updates['ai_api_key']?.toString().trim() ?? '';
      if (actions?.setAiApiKey != null || actions?.resetAiToDefaults != null) {
        if (raw.isNotEmpty && actions?.setAiApiKey != null) {
          await actions!.setAiApiKey!(raw);
        } else if (raw.isEmpty && actions?.resetAiToDefaults != null) {
          await actions!.resetAiToDefaults!();
        } else {
          final secure = _secure;
          raw.isNotEmpty
              ? await secure.saveAiApiKey(raw)
              : await secure.clearAiApiKey();
        }
      } else {
        final secure = _secure;
        raw.isNotEmpty
            ? await secure.saveAiApiKey(raw)
            : await secure.clearAiApiKey();
      }
      updatedEntries['ai_api_key'] =
          raw.isNotEmpty ? '（已设置自定义 API Key）' : '（已清除/使用默认）';
      notices.add('AI API Key 已更新');
    }

    hooks.markCloudBackupDirty?.call();

    final currentSettings = await getSettings();

    return {
      'updated': updatedEntries,
      'summary': notices.join('；'),
      'current_settings': currentSettings,
    };
  }

  Future<DateTime?> _readManualFirstWeekMonday(
    SharedPreferences prefs,
    AppSettingsHooks hooks,
  ) async {
    if (hooks.readManualFirstWeekMonday != null) {
      return hooks.readManualFirstWeekMonday!();
    }
    try {
      final raw = prefs.getString(manualFirstWeekMondayKey);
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
}
