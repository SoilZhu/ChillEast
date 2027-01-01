import '../../l10n/app_localizations.dart';

/// 桌面小组件共用的静态配置与本地化映射表。
abstract final class HomeWidgetConstants {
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
    'scan',
    'recharge',
    'ele_recharge',
    'hot_water',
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
    'jwxt',
    'email_apply',
    'deepseek',
    'vpn',
    'campus_card',
    'keychain',
    'bus',
    'cs_bus',
    'campus_bus_route',
    'dormitory',
    'semester_report',
    'campus_notice',
  ];

  /// 按钮 emoji（保留给「日程 + 快捷」长条组件使用；2x2 快捷组件已改用与 App 一致的矢量图标）。
  static const Map<String, String> functionEmoji = {
    'payment_code': '💳',
    'scan': '📷',
    'recharge': '👛',
    'ele_recharge': '⚡',
    'hot_water': '💧',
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
    'jwxt': '🎓',
    'email_apply': '✉️',
    'deepseek': '✨',
    'vpn': '🔒',
    'campus_card': '💰',
    'keychain': '🔑',
    'bus': '🚌',
    'cs_bus': '🚏',
    'campus_bus_route': '🗺️',
    'xgxt': '🏫',
    'dormitory': '🛏️',
    'semester_report': '📈',
    'campus_notice': '📢',
  };

  /// 功能配色（与外观设置 _masterPool 一致，原生侧为矢量图标着色，按板块统一配色）。
  static const Map<String, int> functionColors = {
    // groupPayment (Payment Blue)
    'payment_code': 0xFF1677FF,
    'scan': 0xFF1677FF,
    'recharge': 0xFF1677FF,
    'ele_recharge': 0xFF1677FF,
    'hot_water': 0xFF1677FF,
    // groupStudy (Lime 700)
    'library': 0xFFAFB42B,
    'empty_classroom': 0xFFAFB42B,
    'score': 0xFFAFB42B,
    'exam': 0xFFAFB42B,
    'jwxt': 0xFFAFB42B,
    'email_apply': 0xFFAFB42B,
    'borrowing_records': 0xFFAFB42B,
    'teaching_eval': 0xFFAFB42B,
    // groupLife (Brand Primary)
    'repairs': 0xFF09C489,
    'leave': 0xFF09C489,
    'questionnaire': 0xFF09C489,
    'sunshine': 0xFF09C489,
    'dormitory': 0xFF09C489,
    'semester_report': 0xFF09C489,
    'campus_notice': 0xFF09C489,
    'ehall': 0xFF09C489,
    // groupTravel (Teal 700)
    'bus': 0xFF00796B,
    'cs_bus': 0xFF00796B,
    'campus_bus_route': 0xFF00796B,
    // groupTools (Pink 700)
    'vpn': 0xFFC2185B,
    'deepseek': 0xFFC2185B,
    // groupMiniApps (Amber 700)
    'xgxt': 0xFFFFA000,
    'gym': 0xFFFFA000,
    'campus_card': 0xFFFFA000,
    'keychain': 0xFFFFA000,
    'physical_test': 0xFFFFA000,
    'info_portal': 0xFFFFA000,
  };

  /// 课程配色（与应用内 CourseColorUtils 同一色板，保证小组件与课表日程页同色）。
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
      case 'scan':
        return l10n.pluginManagerOpenGlobalScan;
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
      case 'jwxt':
        return '教务系统';
      case 'email_apply':
        return '邮箱申请';
      case 'deepseek':
        return '湘农 LLM';
      case 'vpn':
        return l10n.funcVpn;
      case 'campus_card':
        return l10n.funcCampusCard;
      case 'keychain':
        return l10n.funcKeychain;
      case 'ele_recharge':
        return l10n.funcEleRecharge;
      case 'hot_water':
        return l10n.funcHotWater;
      case 'bus':
        return l10n.funcBus;
      case 'cs_bus':
        return l10n.funcCsBus;
      case 'campus_bus_route':
        return l10n.funcCampusBusRoute;
      case 'dormitory':
        return l10n.funcDormitory;
      case 'semester_report':
        return l10n.funcSemesterReport;
      case 'campus_notice':
        return '公告与活动';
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
}
