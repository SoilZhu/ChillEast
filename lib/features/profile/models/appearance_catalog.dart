import 'package:flutter/material.dart';

import '../../../core/services/home_widget_service.dart';
import '../../../core/theme/app_tokens.dart';
import 'appearance_state.dart';

/// Static function/feed pools and default presets for [AppearanceNotifier].
class AppearanceCatalog {
  const AppearanceCatalog._();

  static const List<String> defaultVisibleHomeIds = [
    'payment_code',
    'library',
    'empty_classroom',
    'xgxt',
    'repairs',
    'bus',
    'score',
  ];

  static final List<FunctionItem> masterPool = [
    const FunctionItem(
        id: 'sunshine',
        label: '阳光服务',
        icon: Icons.wb_sunny_outlined,
        color: Color(0xFF09C489)),
    const FunctionItem(
        id: 'questionnaire',
        label: '学工问卷',
        icon: Icons.assignment_outlined,
        color: Color(0xFF3476E6)),
    const FunctionItem(
        id: 'leave',
        label: '请假申请',
        icon: Icons.event_note_outlined,
        color: Color(0xFF009688)),
    const FunctionItem(
        id: 'payment_code',
        label: '付款码',
        icon: Icons.qr_code_scanner_outlined,
        color: Color(0xFF00C853)),
    const FunctionItem(
        id: 'recharge',
        label: '校园卡充值',
        icon: Icons.account_balance_wallet_outlined,
        color: Colors.orange),
    const FunctionItem(
        id: 'library',
        label: '图书馆',
        icon: Icons.library_books_outlined,
        color: Color(0xFF795548)),
    const FunctionItem(
        id: 'empty_classroom',
        label: '空教室',
        icon: Icons.meeting_room_outlined,
        color: Color(0xFF9C27B0)),
    const FunctionItem(
        id: 'ehall',
        label: '办事大厅',
        icon: Icons.account_balance_outlined,
        color: Color(0xFF1E88E5)),
    const FunctionItem(
        id: 'info_portal',
        label: '更多小程序',
        icon: Icons.public_outlined,
        color: Color(0xFF1976D2)),
    const FunctionItem(
        id: 'borrowing_records',
        label: '借阅记录',
        icon: Icons.menu_book_outlined,
        color: Color(0xFF8D6E63)),
    const FunctionItem(
        id: 'xgxt',
        label: '学工系统',
        icon: Icons.connect_without_contact_outlined,
        color: Color(0xFF3476E6)),
    const FunctionItem(
        id: 'jwxt',
        label: '教务系统',
        icon: Icons.school_outlined,
        color: AppPalette.jwxt),
    const FunctionItem(
        id: 'email_apply',
        label: '邮箱申请',
        icon: Icons.mark_email_unread_outlined,
        color: AppPalette.emailApply),
    const FunctionItem(
        id: 'deepseek',
        label: '湘农 LLM',
        icon: Icons.auto_awesome_outlined,
        svgAsset: 'assets/images/deepseek_icon.svg',
        color: AppPalette.deepseek),
    const FunctionItem(
        id: 'repairs',
        label: '报修平台',
        icon: Icons.handyman_outlined,
        color: Colors.blueGrey),
    const FunctionItem(
        id: 'gym',
        label: '场馆预约',
        icon: Icons.sports_basketball_outlined,
        color: Colors.pink),
    const FunctionItem(
        id: 'physical_test',
        label: '体测预约',
        icon: Icons.directions_run_outlined,
        color: Color(0xFFFF5722)),
    const FunctionItem(
        id: 'teaching_eval',
        label: '教评系统',
        icon: Icons.rate_review_outlined,
        color: Colors.cyan),
    const FunctionItem(
        id: 'score',
        label: '成绩查询',
        icon: Icons.article_outlined,
        color: Color(0xFFE63476)),
    const FunctionItem(
        id: 'exam',
        label: '考试安排',
        icon: Icons.assignment_outlined,
        color: Color(0xFF5C6BC0)),
    const FunctionItem(
        id: 'vpn',
        label: 'WebVPN 转换',
        icon: Icons.vpn_lock_outlined,
        color: Color(0xFF607D8B)),
    const FunctionItem(
        id: 'campus_card',
        label: '校园卡',
        icon: Icons.credit_card_outlined,
        color: Color(0xFF008268)),
    const FunctionItem(
        id: 'keychain',
        label: '钥匙串',
        icon: Icons.key_outlined,
        color: AppPalette.keychain),
    const FunctionItem(
        id: 'ele_recharge',
        label: '电费充值',
        icon: Icons.bolt_outlined,
        color: Colors.yellow),
    const FunctionItem(
        id: 'hot_water',
        label: '宿舍热水',
        icon: Icons.water_drop_outlined,
        color: Color(0xFF00BCD4)),
    const FunctionItem(
        id: 'bus',
        label: '实时校车',
        icon: Icons.airport_shuttle_outlined,
        color: Color(0xFF34E676)),
    const FunctionItem(
        id: 'cs_bus',
        label: '长沙实时公交',
        icon: Icons.directions_bus_outlined,
        color: Color(0xFF2196F3)),
    const FunctionItem(
        id: 'campus_bus_route',
        label: '校内公交线路',
        icon: Icons.alt_route_rounded,
        color: Color(0xFF00A86B)),
    const FunctionItem(
        id: 'dormitory',
        label: '我的宿舍',
        icon: Icons.hotel_outlined,
        color: Color(0xFF5C6BC0)),
    const FunctionItem(
        id: 'semester_report',
        label: '学期回顾',
        icon: Icons.history,
        color: Color(0xFF303F9F)),
    const FunctionItem(
        id: 'campus_notice',
        label: '公告与活动',
        icon: Icons.campaign_outlined,
        color: Color(0xFF00897B)),
  ];

  static final List<FunctionItem> feedPool = [
    const FunctionItem(
        id: 'feed_quick',
        label: '快捷功能',
        icon: Icons.apps_rounded,
        color: Color(0xFF09C489)),
    const FunctionItem(
        id: 'feed_library',
        label: '图书馆预约',
        icon: Icons.local_library_outlined,
        color: Color(0xFF795548)),
    const FunctionItem(
        id: 'feed_agenda',
        label: '今日日程',
        icon: Icons.calendar_today_outlined,
        color: Color(0xFF09C489)),
    const FunctionItem(
        id: 'feed_homework',
        label: '作业',
        icon: Icons.assignment_outlined,
        color: Color(0xFFF39C12)),
    const FunctionItem(
        id: 'feed_leave',
        label: '请假申请',
        icon: Icons.event_note_outlined,
        color: Color(0xFF009688)),
    const FunctionItem(
        id: 'feed_repair',
        label: '报修工单',
        icon: Icons.handyman_outlined,
        color: Colors.blueGrey),
    const FunctionItem(
        id: 'feed_ehall_order',
        label: '办事工单',
        icon: Icons.description_outlined,
        color: AppPalette.neutralSlate),
    const FunctionItem(
        id: 'feed_questionnaire',
        label: '待完成的问卷',
        icon: Icons.assignment_outlined,
        color: Color(0xFF2E7D32)),
    const FunctionItem(
        id: 'feed_balance',
        label: '余额',
        icon: Icons.account_balance_wallet_outlined,
        color: Color(0xFF1677FF)),
  ];

  static List<String> defaultGroupOrder() {
    return functionGroups.map((g) => g.titleKey).toList();
  }

  static List<FunctionItem> getDefaultWidgetItems([List<String>? visibleIds]) {
    final activeIds = visibleIds ?? HomeWidgetService.defaultQuickIds;
    final List<FunctionItem> items = [];
    for (final id in activeIds) {
      final template = masterPool.firstWhere(
        (item) => item.id == id,
        orElse: () => const FunctionItem(
          id: 'unknown',
          label: '未知',
          icon: Icons.help_outline,
          color: Colors.grey,
        ),
      );
      if (template.id != 'unknown') {
        items.add(template.copyWith(isVisible: true));
      }
    }
    for (final masterItem in masterPool) {
      if (!items.any((item) => item.id == masterItem.id)) {
        items.add(masterItem.copyWith(isVisible: false));
      }
    }
    return items;
  }

  static List<FunctionItem> getDefaultFeedItems() {
    return List<FunctionItem>.from(feedPool);
  }

  static List<FunctionItem> getDefaultHomeItems() {
    return masterPool
        .map((item) =>
            item.copyWith(isVisible: defaultVisibleHomeIds.contains(item.id)))
        .toList();
  }

  static List<FunctionItem> getDefaultFunctionItems() {
    const functionIds = [
      'payment_code',
      'recharge',
      'ele_recharge',
      'hot_water',
      'library',
      'empty_classroom',
      'repairs',
      'sunshine',
      'questionnaire',
      'leave',
      'dormitory',
      'semester_report',
      'gym',
      'physical_test',
      'borrowing_records',
      'ehall',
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
      'campus_notice',
      'info_portal',
    ];
    final items = functionIds
        .map((id) => masterPool.firstWhere((item) => item.id == id))
        .toList();
    for (final masterItem in masterPool) {
      if (!items.any((e) => e.id == masterItem.id)) {
        items.add(masterItem);
      }
    }
    return items;
  }
}
