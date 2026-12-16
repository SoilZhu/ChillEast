import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../l10n/app_localizations.dart';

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
  static const List<String> defaultQuickIds = [
    'payment_code',
    'library',
    'repairs',
    'empty_classroom',
  ];

  /// 所有可选功能 id（与外观设置共用同一套 id）。
  static const List<String> allFunctionIds = [
    'payment_code',
    'recharge',
    'ele_recharge',
    'library',
    'empty_classroom',
    'repairs',
    'sunshine',
    'ehall',
    'info_portal',
    'borrowing_records',
    'questionnaire',
    'leave',
    'gym',
    'physical_test',
    'xgxt',
    'teaching_eval',
    'score',
    'exam',
    'vpn',
    'campus_card',
    'bus',
    'cs_bus',
    'campus_bus_route',
    'dormitory',
  ];

  /// 按钮 emoji（保留给「日程 + 快捷」长条组件使用；2x2 快捷组件已改用与 App 一致的矢量图标）。
  static const Map<String, String> functionEmoji = {
    'payment_code': '💳',
    'recharge': '👛',
    'ele_recharge': '⚡',
    'library': '📚',
    'empty_classroom': '🚪',
    'ehall': '🏛️',
    'info_portal': '🌐',
    'borrowing_records': '📖',
    'repairs': '🛠️',
    'sunshine': '☀️',
    'questionnaire': '📋',
    'leave': '📄',
    'gym': '🏀',
    'physical_test': '🏃',
    'teaching_eval': '📝',
    'score': '📊',
    'exam': '📅',
    'vpn': '🔒',
    'campus_card': '💰',
    'bus': '🚌',
    'cs_bus': '🚏',
    'campus_bus_route': '🗺️',
    'xgxt': '🏫',
    'dormitory': '🛏️',
  };

  /// 功能配色（与外观设置 _masterPool 一致，原生侧为矢量图标着色）。
  static const Map<String, int> functionColors = {
    'sunshine': 0xFF09C489,
    'ehall': 0xFF1E88E5,
    'info_portal': 0xFF1976D2,
    'borrowing_records': 0xFF8D6E63,
    'questionnaire': 0xFF3476E6,
    'leave': 0xFF009688,
    'payment_code': 0xFF00C853,
    'recharge': 0xFFFF9800,
    'library': 0xFF795548,
    'empty_classroom': 0xFF9C27B0,
    'xgxt': 0xFF3476E6,
    'repairs': 0xFF607D8B,
    'gym': 0xFFE91E63,
    'physical_test': 0xFFFF5722,
    'teaching_eval': 0xFF00BCD4,
    'score': 0xFFE63476,
    'exam': 0xFF5C6BC0,
    'vpn': 0xFF607D8B,
    'campus_card': 0xFF008268,
    'ele_recharge': 0xFFFFEB3B,
    'bus': 0xFF34E676,
    'cs_bus': 0xFF2196F3,
    'campus_bus_route': 0xFF00A86B,
    'dormitory': 0xFF5C6BC0,
  };

  /// 课程配色（与应用内 [CourseColorUtils] 同一色板，保证小组件与课表日程页同色）。
  static const List<int> coursePalette = [
    0xFFEF5350,
    0xFFE53935,
    0xFFD32F2F,
    0xFFEC407A,
    0xFFD81B60,
    0xFFC2185B,
    0xFFAB47BC,
    0xFF8E24AA,
    0xFF7B1FA2,
    0xFF7E57C2,
    0xFF5E35B1,
    0xFF512DA8,
    0xFF5C6BC0,
    0xFF3949AB,
    0xFF303F9F,
    0xFF42A5F5,
    0xFF1E88E5,
    0xFF1976D2,
    0xFF03A9F4,
    0xFF0288D1,
    0xFF00BCD4,
    0xFF0097A7,
    0xFF26A69A,
    0xFF00897B,
    0xFF00796B,
    0xFF66BB6A,
    0xFF43A047,
    0xFF388E3C,
    0xFF8BC34A,
    0xFF689F38,
    0xFFC0CA33,
    0xFF9E9D24,
    0xFFFFA000,
    0xFFFF9800,
    0xFFFB8C00,
    0xFFF57C00,
    0xFFFF7043,
    0xFFF4511E,
    0xFFE64A19,
    0xFF8D6E63,
  ];

  static const int homeworkAccent = 0xFFF39C12;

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
    String title = '',
  }) {
    final picked = ids.where(allFunctionIds.contains).take(4).toList();
    final items = picked
        .map((id) => {
              'id': id,
              'label': labelOf(id),
              'emoji': functionEmoji[id] ?? '🔹',
              'color': functionColors[id] ?? 0xFF09C489,
            })
        .toList();
    return {'title': title, 'items': items};
  }

  // ---------- 本地化 ----------

  static String functionLabel(AppLocalizations l10n, String id) {
    switch (id) {
      case 'sunshine':
        return l10n.funcSunshine;
      case 'questionnaire':
        return l10n.funcQuestionnaire;
      case 'leave':
        return l10n.funcLeave;
      case 'payment_code':
        return l10n.funcPaymentCode;
      case 'recharge':
        return l10n.funcRecharge;
      case 'library':
        return l10n.funcLibrary;
      case 'empty_classroom':
        return l10n.funcEmptyClassroom;
      case 'ehall':
        return l10n.funcEhall;
      case 'info_portal':
        return l10n.funcInfoPortal;
      case 'borrowing_records':
        return l10n.funcBorrowingRecords;
      case 'xgxt':
        return l10n.funcXgxt;
      case 'repairs':
        return l10n.funcRepairs;
      case 'gym':
        return l10n.funcGym;
      case 'physical_test':
        return l10n.funcPhysicalTest;
      case 'teaching_eval':
        return l10n.funcTeachingEval;
      case 'score':
        return l10n.funcScore;
      case 'exam':
        return l10n.examSchedule;
      case 'vpn':
        return l10n.funcVpn;
      case 'campus_card':
        return l10n.funcCampusCard;
      case 'ele_recharge':
        return l10n.funcEleRecharge;
      case 'bus':
        return l10n.funcBus;
      case 'cs_bus':
        return l10n.funcCsBus;
      case 'campus_bus_route':
        return l10n.funcCampusBusRoute;
      case 'dormitory':
        return l10n.funcDormitory;
      default:
        return id;
    }
  }

  static String weekdayName(AppLocalizations l10n, int weekday) {
    switch (weekday) {
      case DateTime.monday:
        return l10n.weekdayMon;
      case DateTime.tuesday:
        return l10n.weekdayTue;
      case DateTime.wednesday:
        return l10n.weekdayWed;
      case DateTime.thursday:
        return l10n.weekdayThu;
      case DateTime.friday:
        return l10n.weekdayFri;
      case DateTime.saturday:
        return l10n.weekdaySat;
      default:
        return l10n.weekdaySun;
    }
  }

  static String monthName(AppLocalizations l10n, int month) {
    switch (month) {
      case 1:
        return l10n.month1;
      case 2:
        return l10n.month2;
      case 3:
        return l10n.month3;
      case 4:
        return l10n.month4;
      case 5:
        return l10n.month5;
      case 6:
        return l10n.month6;
      case 7:
        return l10n.month7;
      case 8:
        return l10n.month8;
      case 9:
        return l10n.month9;
      case 10:
        return l10n.month10;
      case 11:
        return l10n.month11;
      default:
        return l10n.month12;
    }
  }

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
          .where(allFunctionIds.contains)
          .toList();
      if (ids.isEmpty) return List<String>.from(defaultQuickIds);
      return ids;
    } catch (_) {
      return List<String>.from(defaultQuickIds);
    }
  }

  Future<void> saveWidgetQuickIds(List<String> ids) async {
    final valid = ids.where(allFunctionIds.contains).take(4).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(quickIdsKey, jsonEncode(valid));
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
      final quick = buildQuickMap(
        ids: ids,
        labelOf: (id) => functionLabel(l10n, id),
        title: l10n.quickActions,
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
