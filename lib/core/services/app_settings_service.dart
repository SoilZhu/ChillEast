import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../ai/ai_provider.dart';
import '../state/campus_proxy_provider.dart';
import '../state/locale_provider.dart';
import '../storage/local_key_value_store.dart';
import '../utils/secure_storage_helper.dart';
import 'analytics_service.dart';

part 'app_settings_hooks.dart';
part 'app_settings_helpers.dart';

final appSettingsServiceProvider = Provider<AppSettingsService>((ref) {
  return AppSettingsService(
    secureStorage: ref.watch(secureStorageHelperProvider),
    kvStore: ref.watch(localKeyValueStoreProvider),
    actions: AppSettingsActions.fromRef(ref),
    hooks: ref.watch(appSettingsHooksProvider),
  );
});

/// 应用全局设置读取与管理服务
class AppSettingsService {
  final SecureStorageHelper _secureStorage;
  final LocalKeyValueStore _kvStore;
  final AppSettingsActions? _actions;
  final AppSettingsHooks _hooks;

  AppSettingsService({
    required SecureStorageHelper secureStorage,
    LocalKeyValueStore kvStore = const SharedPreferencesKeyValueStore(),
    AppSettingsActions? actions,
    AppSettingsHooks hooks = const AppSettingsHooks(),
  })  : _secureStorage = secureStorage,
        _kvStore = kvStore,
        _actions = actions,
        _hooks = hooks;

  SecureStorageHelper get _secure => _secureStorage;

  static const String timetableAutoSyncKey = 'timetable_auto_sync_enabled';
  static const String timetableShowEndTimeKey = 'timetable_show_end_time';
  static const String timetableSubscriptionEnabledKey =
      'timetable_subscription_enabled';
  static const String homeworkReminderModeKey = 'homework_reminder_mode';
  static const String homeworkRepeatEnabledKey = 'homework_repeat_enabled';
  static const String homeworkRepeatIntervalKey =
      'homework_repeat_interval_minutes';
  static const String homeworkRemindAfterDueKey = 'homework_remind_after_due';
  static const String cloudBackupAutoSyncKey = 'cloud_backup_auto_sync';
  static const String manualFirstWeekMondayKey =
      'timetable_first_week_monday_manual';

  static const List<String> validHomeworkReminderModes = [
    'follow_course',
    'repeat',
    'once',
  ];

  static const List<String> validCampusProxyModes = [
    'auto',
    'direct',
    'webvpn',
  ];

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
  Future<Map<String, dynamic>> getSettings() => _readAppSettingsSnapshot(
        prefs: _kvStore,
        secure: _secure,
        hooks: _hooks,
        actions: _actions,
      );

  /// 更新设置项
  Future<Map<String, dynamic>> updateSettings(
    Map<String, dynamic> updates,
  ) async {
    final updatedEntries = <String, dynamic>{};
    final notices = <String>[];
    final prefs = _kvStore;
    final actions = _actions;
    final hooks = _hooks;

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

    // 2.1 作业提醒模式
    if (updates.containsKey('homework_reminder_mode')) {
      final raw = updates['homework_reminder_mode']?.toString().trim() ?? '';
      final mode = _normalizeHomeworkReminderMode(raw);
      if (mode != null) {
        if (actions?.setHomeworkReminderMode != null) {
          await actions!.setHomeworkReminderMode!(mode);
        } else {
          await prefs.setString(homeworkReminderModeKey, mode);
          await prefs.setBool(homeworkRepeatEnabledKey, mode == 'repeat');
        }
        updatedEntries['homework_reminder_mode'] = mode;
        notices.add('作业提醒模式已设置为: ${_homeworkModeLabel(mode)}');
      } else if (raw.isNotEmpty) {
        notices.add('不支持的作业提醒模式: $raw');
      }
    }

    // 2.2 作业重复提醒间隔（分钟）
    if (updates.containsKey('homework_repeat_interval_minutes')) {
      final raw = updates['homework_repeat_interval_minutes'];
      if (raw is num) {
        final clamped = raw.toInt().clamp(5, 1440);
        if (actions?.setHomeworkRepeatIntervalMinutes != null) {
          await actions!.setHomeworkRepeatIntervalMinutes!(clamped);
        } else {
          await prefs.setInt(homeworkRepeatIntervalKey, clamped);
        }
        updatedEntries['homework_repeat_interval_minutes'] = clamped;
        notices.add('作业重复提醒间隔已设置为: $clamped分钟');
      }
    }

    // 2.3 作业截止后是否继续提醒
    if (updates.containsKey('homework_remind_after_due')) {
      final raw = updates['homework_remind_after_due'];
      if (raw is bool) {
        if (actions?.setHomeworkRemindAfterDue != null) {
          await actions!.setHomeworkRemindAfterDue!(raw);
        } else {
          await prefs.setBool(homeworkRemindAfterDueKey, raw);
        }
        updatedEntries['homework_remind_after_due'] = raw;
        notices.add('作业截止后继续提醒已${raw ? "开启" : "关闭"}');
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

    // 6.1 课表周视图显示下课时间
    if (updates.containsKey('timetable_show_end_time')) {
      final raw = updates['timetable_show_end_time'];
      if (raw is bool) {
        if (actions?.setTimetableShowEndTime != null) {
          await actions!.setTimetableShowEndTime!(raw);
        } else {
          await prefs.setBool(timetableShowEndTimeKey, raw);
        }
        updatedEntries['timetable_show_end_time'] = raw;
        notices.add('课表显示下课时间已${raw ? "开启" : "关闭"}');
      }
    }

    // 6.2 课表日历订阅开关
    if (updates.containsKey('timetable_subscription_enabled')) {
      final raw = updates['timetable_subscription_enabled'];
      if (raw is bool) {
        if (actions?.setTimetableSubscriptionEnabled != null) {
          await actions!.setTimetableSubscriptionEnabled!(raw);
        } else {
          await prefs.setBool(timetableSubscriptionEnabledKey, raw);
        }
        updatedEntries['timetable_subscription_enabled'] = raw;
        notices.add('课表日历订阅已${raw ? "开启" : "关闭"}');
      }
    }

    // 6.3 校园网络代理模式
    if (updates.containsKey('campus_proxy_mode')) {
      final raw = updates['campus_proxy_mode']?.toString().trim() ?? '';
      final mode = _normalizeCampusProxyMode(raw);
      if (mode != null) {
        if (actions?.setCampusProxyMode != null) {
          await actions!.setCampusProxyMode!(mode);
        } else {
          await prefs.setString(CampusProxyModeNotifier.storageKey, mode);
        }
        updatedEntries['campus_proxy_mode'] = mode;
        notices.add('校园网络代理模式已设置为: ${_campusProxyModeLabel(mode)}');
      } else if (raw.isNotEmpty) {
        notices.add('不支持的代理模式: $raw');
      }
    }

    // 6.4 匿名活跃统计开关
    if (updates.containsKey('analytics_enabled')) {
      final raw = updates['analytics_enabled'];
      if (raw is bool) {
        if (actions?.setAnalyticsEnabled != null) {
          await actions!.setAnalyticsEnabled!(raw);
        } else {
          await prefs.setBool(AnalyticsService.enabledKey, raw);
        }
        updatedEntries['analytics_enabled'] = raw;
        notices.add('匿名统计已${raw ? "开启" : "关闭"}');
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
      updatedEntries['ai_model'] = raw.isNotEmpty ? raw : '（已恢复默认模型）';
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
}
