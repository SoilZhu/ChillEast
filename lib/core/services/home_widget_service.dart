import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_localizations.dart';
import 'home_widget_constants.dart';

/// 桌面小组件（Android AppWidget）数据同步服务。
///
/// 三个小组件共用两份 JSON 数据，均存在 SharedPreferences 里，
/// 原生侧直接读取 `flutter.<key>` 前缀的 key（shared_preferences 插件约定）：
/// - `widget_agenda_json`：今日/明日日程
/// - `widget_quick_json`：快捷功能按钮（独立配置，不跟随首页）
///
/// 写完数据后通过 `home_widget` MethodChannel 通知原生刷新。
class HomeWidgetService {
  static Future<Map<String, dynamic>> Function(AppLocalizations l10n)? agendaDataBuilder;
  static Future<Map<String, dynamic>> Function(AppLocalizations l10n)? weekDataBuilder;
  static Future<Map<String, dynamic>> Function(AppLocalizations l10n)? balanceDataBuilder;

  static const String agendaJsonKey = 'widget_agenda_json';
  static const String weekJsonKey = 'widget_week_json';
  static const String quickIdsKey = 'widget_quick_ids';
  static const String quickJsonKey = 'widget_quick_json';
  static const String quickShowLabelsKey = 'widget_quick_show_labels';
  static const String balanceJsonKey = 'widget_balance_json';
  static const String updatedAtKey = 'widget_updated_at';

  static const double lowElectricityBalanceThreshold = 10.0;

  static String? _cachedCardName;
  static String? _cachedCardIdSerial;
  static String? _cachedCardBalance;
  static bool _cachedHasCardInfo = false;
  static List<Map<String, dynamic>> _cachedElectricityRooms = const [];

  static String? get cachedCardName => _cachedCardName;
  static String? get cachedCardIdSerial => _cachedCardIdSerial;
  static String? get cachedCardBalance => _cachedCardBalance;
  static bool get cachedHasCardInfo => _cachedHasCardInfo;
  static List<Map<String, dynamic>> get cachedElectricityRooms =>
      _cachedElectricityRooms;

  static const MethodChannel _channel = MethodChannel('home_widget');

  /// 快捷功能独立配置的默认值（4 个，对应 2x2 与长条横排）。
  static const List<String> defaultQuickIds =
      HomeWidgetConstants.defaultQuickIds;

  /// 所有可选功能 id（与外观设置共用同一套 id）。
  static const List<String> allFunctionIds = HomeWidgetConstants.allFunctionIds;

  /// 按钮 emoji（保留给「日程 + 快捷」长条组件使用；2x2 快捷组件已改用与 App 一致的矢量图标）。
  static const Map<String, String> functionEmoji =
      HomeWidgetConstants.functionEmoji;

  /// 功能配色（与首页快捷功能、功能页、外观排序页共用 AppPalette.functionColorMap）。
  static final Map<String, int> functionColors =
      HomeWidgetConstants.functionColors;

  /// 课程配色（与应用内 [CourseColorUtils] 同一色板，保证小组件与课表日程页同色）。
  static const List<int> coursePalette = HomeWidgetConstants.coursePalette;

  static const int homeworkAccent = 0xFFF39C12;

  static const int examAccent = 0xFFE53935;

  // ---------- 纯函数（可单元测试） ----------

  /// 22 点规则：22:00 后预览明天，否则预览今天（只保留年月日）。
  static DateTime previewDateFor(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    if (now.hour >= 22) return today.add(const Duration(days: 1));
    return today;
  }

  static bool isTomorrowPreview(DateTime now) => now.hour >= 22;

  /// 稳定字符串哈希（djb2），避免 Dart String.hashCode 跨运行不一致。
  static int stableHash(String input) {
    var hash = 5381;
    for (final rune in input.runes) {
      hash = ((hash << 5) + hash + rune) & 0xFFFFFFFF;
    }
    return hash;
  }

  /// 提取关键闹钟唤醒时刻（下课时刻、作业截止、每日 22:00 切明日、每日 00:00 跨天）。
  static List<int> extractAlarmTimestamps({
    required DateTime now,
    required List<Map<String, dynamic>> days,
  }) {
    final nowMs = now.millisecondsSinceEpoch;
    final alarmSet = <int>{};

    for (final day in days) {
      final dateStr = day['date'] as String?;
      if (dateStr == null) continue;
      final parts = dateStr.split('-');
      if (parts.length != 3) continue;
      final year = int.tryParse(parts[0]);
      final month = int.tryParse(parts[1]);
      final dayNum = int.tryParse(parts[2]);
      if (year == null || month == null || dayNum == null) continue;

      // 1. 每日 22:00:01（切明日）
      final switchTomorrow =
          DateTime(year, month, dayNum, 22, 0, 1).millisecondsSinceEpoch;
      if (switchTomorrow > nowMs) {
        alarmSet.add(switchTomorrow);
      }

      // 2. 每日 00:00:01（跨天）
      final switchMidnight =
          DateTime(year, month, dayNum, 0, 0, 1).millisecondsSinceEpoch;
      if (switchMidnight > nowMs) {
        alarmSet.add(switchMidnight);
      }

      // 3. 课程下课时刻与作业截止时刻（+1秒，保证到点时已过期）
      final items = day['items'] as List<dynamic>?;
      if (items != null) {
        for (final item in items) {
          if (item is Map) {
            final endMs = item['endTimeMs'] as int? ?? 0;
            if (endMs > nowMs) {
              alarmSet.add(endMs + 1000);
            }
          }
        }
      }
    }

    final sorted = alarmSet.toList()..sort();
    return sorted.take(30).toList();
  }

  /// 判断小组件点击动作是否为受支持的功能跳转。
  static bool isSupportedWidgetAction(String action) {
    return allFunctionIds.contains(action) ||
        action.startsWith('plugin:') ||
        action == 'ele_recharge_0' ||
        action == 'ele_recharge_1';
  }

  /// 组装校园卡与宿舍电费余额数据（供 2x2 / 4x2 余额小组件使用）。
  static Map<String, dynamic> buildBalanceMap({
    required String cardTitle,
    required String cardSubtitle,
    required String? cardBalance,
    required bool hasCardInfo,
    required String electricityTitle,
    required String unboundTitle,
    required String unboundHint,
    required List<Map<String, dynamic>> rooms,
  }) {
    final formattedCardBalance =
        hasCardInfo && cardBalance != null && cardBalance.isNotEmpty
            ? '¥$cardBalance'
            : '¥--';

    final formattedRooms = <Map<String, dynamic>>[];
    for (final room in rooms.take(2)) {
      final rawBal = room['rawBalance'] as String?;
      final parsedBal = rawBal != null ? double.tryParse(rawBal) : null;
      final balanceText = parsedBal != null
          ? '¥${parsedBal.toStringAsFixed(2)}'
          : (rawBal != null && rawBal.isNotEmpty ? '¥$rawBal' : '¥--');
      final isLow =
          parsedBal != null && parsedBal <= lowElectricityBalanceThreshold;
      formattedRooms.add({
        'slot': room['slot'] ?? 0,
        'title': room['title'] ?? electricityTitle,
        'subtitle': room['subtitle'] ?? '',
        'shortName': room['shortName'] ?? (room['subtitle'] ?? ''),
        'balanceText': balanceText,
        'isLow': isLow,
      });
    }

    return {
      'card': {
        'title': cardTitle,
        'subtitle': cardSubtitle,
        'balanceText': formattedCardBalance,
        'hasInfo': hasCardInfo,
      },
      'electricity': {
        'title': electricityTitle,
        'unboundTitle': unboundTitle,
        'unboundHint': unboundHint,
        'rooms': formattedRooms,
      },
    };
  }

  /// 组装快捷功能数据（按传入的 ids 顺序最多取 4 个；少于 4 个不再自动补齐，原生组件上留空）。
  static Map<String, dynamic> buildQuickMap({
    required List<String> ids,
    required String Function(String id) labelOf,
    Map<String, Map<String, dynamic>> dynamicMeta = const {},
    String title = '',
    bool showLabels = false,
  }) {
    bool isKnown(String id) =>
        allFunctionIds.contains(id) || dynamicMeta.containsKey(id);
    final picked = ids.where(isKnown).take(4).toList();
    final items = picked.map((id) {
      final meta = dynamicMeta[id];
      if (meta != null) {
        return {
          'id': id,
          'label': (meta['label'] as String?) ?? labelOf(id),
          'emoji': (meta['emoji'] as String?) ?? '🧩',
          'icon': (meta['icon'] as String?) ?? 'extension',
          'color': (meta['color'] as int?) ?? 0xFF09C489,
        };
      }
      return {
        'id': id,
        'label': labelOf(id),
        'emoji': functionEmoji[id] ?? '🔹',
        'icon': id,
        'color': functionColors[id] ?? 0xFF09C489,
      };
    }).toList();
    return {'title': title, 'items': items, 'showLabels': showLabels};
  }

  // ---------- 本地化 ----------

  static String functionLabel(AppLocalizations l10n, String id) =>
      HomeWidgetConstants.functionLabel(l10n, id);

  static String weekdayName(AppLocalizations l10n, int weekday) =>
      HomeWidgetConstants.weekdayName(l10n, weekday);

  static String monthName(AppLocalizations l10n, int month) =>
      HomeWidgetConstants.monthName(l10n, month);

  // ---------- 持久化与同步 ----------

  Future<List<String>> getWidgetQuickIds({SharedPreferences? prefs}) async {
    final sp = prefs ?? await SharedPreferences.getInstance();
    try {
      final raw = sp.getString(quickIdsKey);
      if (raw == null) return List<String>.from(defaultQuickIds);
      final decoded = jsonDecode(raw);
      if (decoded is! List) return List<String>.from(defaultQuickIds);
      final ids = decoded
          .map((e) => e.toString())
          .where(isSupportedWidgetAction)
          .toList();
      if (ids.isEmpty) return List<String>.from(defaultQuickIds);
      return ids;
    } catch (_) {
      return List<String>.from(defaultQuickIds);
    }
  }

  Future<void> saveWidgetQuickIds(
    List<String> ids, {
    Map<String, Map<String, dynamic>> dynamicMeta = const {},
  }) async {
    final valid = ids
        .where((id) => allFunctionIds.contains(id) || dynamicMeta.containsKey(id) || id.startsWith('plugin:'))
        .take(4)
        .toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(quickIdsKey, jsonEncode(valid));
    if (dynamicMeta.isNotEmpty) {
      await prefs.setString('widget_dynamic_meta_json', jsonEncode(dynamicMeta));
    }
    await syncWidgets(prefs: prefs);
  }

  /// 读取当前语言并解析为 Locale（跟随系统时按设备语言粗略判断）。
  Future<AppLocalizations> _resolveLocalizations(
      SharedPreferences prefs) async {
    final code = prefs.getString('app_language_code');
    try {
      if (code != null && code.isNotEmpty && code != 'system') {
        final locale = _localeFromCode(code);
        if (locale != null) return lookupAppLocalizations(locale);
      }
      final device = PlatformDispatcher.instance.locale;
      return lookupAppLocalizations(device);
    } catch (_) {
      return lookupAppLocalizations(const Locale('zh'));
    }
  }

  Locale? _localeFromCode(String code) {
    switch (code) {
      case 'zh':
        return const Locale('zh');
      case 'zh_HK':
        return const Locale('zh', 'HK');
      case 'zh_TW':
        return const Locale('zh', 'TW');
      case 'en':
        return const Locale('en');
      case 'ja':
        return const Locale('ja');
      case 'es':
        return const Locale('es');
      case 'fr':
        return const Locale('fr');
      case 'pt':
        return const Locale('pt');
      case 'ru':
        return const Locale('ru');
      default:
        // 方言等小语种的组件文案回退中文，避免缺 key 崩溃
        return const Locale('zh');
    }
  }

  /// 全量同步：重新计算日程 + 快捷按钮并通知原生刷新。
  Future<void> syncWidgets({SharedPreferences? prefs}) async {
    List<int> alarms = [];
    try {
      final sp = prefs ?? await SharedPreferences.getInstance();
      final l10n = await _resolveLocalizations(sp);

      final ids = await getWidgetQuickIds(prefs: sp);
      final dynamicMeta = <String, Map<String, dynamic>>{};
      try {
        final rawMeta = sp.getString('widget_dynamic_meta_json');
        if (rawMeta != null && rawMeta.isNotEmpty) {
          final decoded = jsonDecode(rawMeta);
          if (decoded is Map) {
            decoded.forEach((key, value) {
              if (key is String && value is Map) {
                dynamicMeta[key] = Map<String, dynamic>.from(value);
              }
            });
          }
        }
      } catch (_) {}
      final showLabels = sp.getBool(quickShowLabelsKey) ?? false;
      final quick = buildQuickMap(
        ids: ids,
        labelOf: (id) => functionLabel(l10n, id),
        dynamicMeta: dynamicMeta,
        title: l10n.quickActions,
        showLabels: showLabels,
      );
      await sp.setString(quickJsonKey, jsonEncode(quick));

      final agenda = await buildAgendaData(l10n);
      alarms = (agenda['alarms'] as List<dynamic>?)?.cast<int>() ?? [];
      await sp.setString(agendaJsonKey, jsonEncode(agenda));

      final week = await buildWeekData(l10n);
      await sp.setString(weekJsonKey, jsonEncode(week));

      final balance = await buildBalanceData(l10n);
      if (balance.isNotEmpty) {
        await sp.setString(balanceJsonKey, jsonEncode(balance));
      }

      await sp.setInt(updatedAtKey, DateTime.now().millisecondsSinceEpoch);
    } catch (e) {
      debugPrint('⚠️ HomeWidget sync failed: $e');
    }
    try {
      await _channel.invokeMethod('updateWidgets', {
        'alarms': alarms,
      });
    } catch (_) {
      // 原生侧尚未就绪（如桌面暂无小组件）时忽略
    }
  }

  /// 更新校园卡余额快照并刷新桌面小组件。
  void updateCardBalanceCache({
    required String? name,
    required String? idserial,
    required String? balance,
    required bool hasInfo,
  }) {
    _cachedCardName = name;
    _cachedCardIdSerial = idserial;
    _cachedCardBalance = balance;
    _cachedHasCardInfo = hasInfo;
    syncBalance();
  }

  /// 更新宿舍电费余额快照并刷新桌面小组件。
  void updateElectricityBalanceCache(List<Map<String, dynamic>> rooms) {
    _cachedElectricityRooms = List<Map<String, dynamic>>.unmodifiable(rooms);
    syncBalance();
  }

  /// 仅同步校园卡与宿舍电费余额数据并通知原生刷新。
  Future<void> syncBalance({SharedPreferences? prefs}) async {
    try {
      final sp = prefs ?? await SharedPreferences.getInstance();
      final l10n = await _resolveLocalizations(sp);
      final balance = await buildBalanceData(l10n);
      if (balance.isNotEmpty) {
        await sp.setString(balanceJsonKey, jsonEncode(balance));
        await sp.setInt(updatedAtKey, DateTime.now().millisecondsSinceEpoch);
      }
    } catch (e) {
      debugPrint('⚠️ HomeWidget balance sync failed: $e');
    }
    try {
      await _channel.invokeMethod('updateWidgets', const <String, dynamic>{});
    } catch (_) {
      // 原生侧尚未就绪（如桌面暂无小组件）时忽略
    }
  }

  /// 退出登录时清除小组件的日程数据
  Future<void> clearWidgets() async {
    try {
      _cachedCardName = null;
      _cachedCardIdSerial = null;
      _cachedCardBalance = null;
      _cachedHasCardInfo = false;
      _cachedElectricityRooms = const [];
      final sp = await SharedPreferences.getInstance();
      await sp.remove(agendaJsonKey);
      await sp.remove(weekJsonKey);
      await sp.remove(balanceJsonKey);
      await sp.remove(updatedAtKey);
      await _channel.invokeMethod('updateWidgets', {
        'alarms': <int>[],
      });
    } catch (e) {
      debugPrint('⚠️ Clear HomeWidget data failed: $e');
    }
  }

  /// 计算当前应展示的日程及未来 7 天日程（由应用层注入实现）。
  Future<Map<String, dynamic>> buildAgendaData(AppLocalizations l10n) async {
    final builder = agendaDataBuilder;
    if (builder == null) return <String, dynamic>{};
    return builder(l10n);
  }

  /// 计算本周课表数据（供 4x4 周视图小组件使用，由应用层注入实现）。
  Future<Map<String, dynamic>> buildWeekData(AppLocalizations l10n) async {
    final builder = weekDataBuilder;
    if (builder == null) return <String, dynamic>{};
    return builder(l10n);
  }

  /// 计算校园卡与宿舍电费余额数据（供 2x2 / 4x2 余额小组件使用，由应用层注入实现）。
  Future<Map<String, dynamic>> buildBalanceData(AppLocalizations l10n) async {
    final builder = balanceDataBuilder;
    if (builder == null) return <String, dynamic>{};
    return builder(l10n);
  }

  /// 取出原生侧暂存的小组件点击动作（取后即清）。
  Future<String?> consumeInitialWidgetAction() async {
    try {
      return await _channel.invokeMethod<String>('getInitialWidgetAction');
    } catch (_) {
      return null;
    }
  }

  /// 当前系统与桌面是否支持程序化添加桌面小组件（Android 8.0+）。
  Future<bool> isRequestPinWidgetSupported() async {
    try {
      final supported =
          await _channel.invokeMethod<bool>('isRequestPinWidgetSupported');
      return supported ?? false;
    } catch (_) {
      return false;
    }
  }

  /// 调用系统「添加到主屏幕」弹窗添加指定类型的桌面小组件。
  Future<bool> requestPinWidget(String widgetType) async {
    try {
      final ok = await _channel.invokeMethod<bool>(
        'requestPinWidget',
        {'type': widgetType},
      );
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }
}
