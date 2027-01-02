import 'package:flutter/material.dart';
import '../../../core/utils/l10n_extension.dart';

class FunctionItem {
  final String id;
  final String label;
  final IconData icon;
  final Color color;
  final String? svgAsset;
  final bool isVisible;

  const FunctionItem({
    required this.id,
    required this.label,
    required this.icon,
    required this.color,
    this.svgAsset,
    this.isVisible = true,
  });

  FunctionItem copyWith({
    String? label,
    IconData? icon,
    Color? color,
    String? svgAsset,
    bool? isVisible,
  }) {
    return FunctionItem(
      id: id,
      label: label ?? this.label,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      svgAsset: svgAsset ?? this.svgAsset,
      isVisible: isVisible ?? this.isVisible,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'isVisible': isVisible,
    };
  }

  factory FunctionItem.fromJson(
      Map<String, dynamic> json, FunctionItem template) {
    return template.copyWith(
      isVisible: json['isVisible'] ?? template.isVisible,
    );
  }
}

class AppearanceState {
  final List<FunctionItem> homeItems;
  final List<FunctionItem> functionItems;
  final List<FunctionItem> feedItems;
  final List<FunctionItem> widgetItems;
  final List<String> functionGroupOrder;
  final List<String> hiddenFunctionGroups;
  final bool feedAutoSort;
  final bool showQuickWidgetLabels;

  const AppearanceState({
    required this.homeItems,
    required this.functionItems,
    required this.feedItems,
    required this.widgetItems,
    required this.functionGroupOrder,
    required this.hiddenFunctionGroups,
    this.feedAutoSort = false,
    this.showQuickWidgetLabels = false,
  });

  AppearanceState copyWith({
    List<FunctionItem>? homeItems,
    List<FunctionItem>? functionItems,
    List<FunctionItem>? feedItems,
    List<FunctionItem>? widgetItems,
    List<String>? functionGroupOrder,
    List<String>? hiddenFunctionGroups,
    bool? feedAutoSort,
    bool? showQuickWidgetLabels,
  }) {
    return AppearanceState(
      homeItems: homeItems ?? this.homeItems,
      functionItems: functionItems ?? this.functionItems,
      feedItems: feedItems ?? this.feedItems,
      widgetItems: widgetItems ?? this.widgetItems,
      functionGroupOrder: functionGroupOrder ?? this.functionGroupOrder,
      hiddenFunctionGroups: hiddenFunctionGroups ?? this.hiddenFunctionGroups,
      feedAutoSort: feedAutoSort ?? this.feedAutoSort,
      showQuickWidgetLabels:
          showQuickWidgetLabels ?? this.showQuickWidgetLabels,
    );
  }
}

/// 功能页分组：成员 id 固定归属，组内展示顺序来自 functionItems
class FunctionGroup {
  final String titleKey;
  final List<String> ids;
  const FunctionGroup({required this.titleKey, required this.ids});
}

const List<FunctionGroup> functionGroups = [
  FunctionGroup(
      titleKey: 'groupPayment',
      ids: ['payment_code', 'scan', 'recharge', 'ele_recharge', 'hot_water']),
  FunctionGroup(
      titleKey: 'groupStudy',
      ids: [
        'library',
        'empty_classroom',
        'score',
        'exam',
        'jwxt',
        'teaching_eval',
        'email_apply',
      ]),
  FunctionGroup(
      titleKey: 'groupLife',
      ids: [
        'repairs',
        'leave',
        'questionnaire',
        'sunshine',
        'dormitory',
        'semester_report',
        'campus_notice',
        'ehall',
      ]),
  FunctionGroup(
      titleKey: 'groupTravel', ids: ['bus', 'cs_bus', 'campus_bus_route']),
  FunctionGroup(titleKey: 'groupTools', ids: ['vpn', 'deepseek']),
  FunctionGroup(titleKey: 'groupMiniApps', ids: [
    'xgxt',
    'gym',
    'campus_card',
    'keychain',
    'physical_test',
    'info_portal',
  ]),
  FunctionGroup(titleKey: 'groupPlugins', ids: []),
];

String functionGroupTitle(BuildContext context, String titleKey) {
  final l10n = context.l10n;
  switch (titleKey) {
    case 'groupPayment':
      return l10n.groupPayment;
    case 'groupStudy':
      return l10n.groupStudy;
    case 'groupLife':
      return l10n.groupLife;
    case 'groupTravel':
      return l10n.groupTravel;
    case 'groupTools':
      return l10n.groupTools;
    case 'groupMiniApps':
      return l10n.groupMiniApps;
    case 'groupPlugins':
      return l10n.pluginFunctionsGroupTitle;
    default:
      return '';
  }
}

extension FunctionItemLocalization on FunctionItem {
  String getLocalizedTitle(BuildContext context) {
    if (id.startsWith('plugin:')) return label;
    final l10n = context.l10n;
    switch (id) {
      case 'info_portal':
        return l10n.funcInfoPortal;
      case 'borrowing_records':
        return l10n.funcBorrowingRecords;
      case 'ehall':
        return l10n.funcEhall;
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
      case 'feed_quick':
        return l10n.quickActions;
      case 'feed_library':
        return l10n.libraryReservation;
      case 'feed_agenda':
        return l10n.todayAgenda;
      case 'feed_homework':
        return l10n.tabHomework;
      case 'feed_questionnaire':
        return l10n.pendingQuestionnaires;
      case 'feed_leave':
        return l10n.funcLeave;
      case 'feed_repair':
        return l10n.repairWorkOrders;
      case 'feed_ehall_order':
        return l10n.ehallWorkOrders;
      case 'feed_balance':
        return l10n.feedBalance;
      case 'feed_campus_card':
        return l10n.campusCardBalance;
      case 'feed_electricity':
        return l10n.dormitoryElectricity;
      default:
        return label;
    }
  }
}
