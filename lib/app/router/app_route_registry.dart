import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../features/auth/screens/login_screen.dart';
import '../../features/campus_bus/screens/campus_bus_map_screen.dart';
import '../../features/campus_notice/screens/campus_notice_screen.dart';
import '../../features/deepseek/screens/deepseek_screen.dart';
import '../../features/dormitory/screens/dormitory_screen.dart';
import '../../features/ehall/screens/ehall_home_screen.dart';
import '../../features/ehall/screens/ehall_orders_screen.dart';
import '../../features/email_apply/screens/email_apply_screen.dart';
import '../../features/exam/screens/exam_screen.dart';
import '../../features/campus_bus/screens/bus_tracking_screen.dart';
import '../../features/homework/screens/homework_screen.dart';
import '../../features/leave/screens/leave_apply_screen.dart';
import '../../features/leave/screens/leave_list_screen.dart';
import '../../features/library/screens/library_book_search_screen.dart';
import '../../features/library/screens/library_borrowing_records_screen.dart';
import '../../features/library/screens/library_reserve_history_screen.dart';
import '../../features/library/screens/library_home_screen.dart';
import '../../features/notice/screens/notice_list_screen.dart';
import '../../features/profile/screens/about_screen.dart';
import '../../features/profile/screens/ai_memory_screen.dart';
import '../../features/profile/screens/ai_settings_screen.dart';
import '../../features/profile/screens/appearance_settings_screen.dart';
import '../../features/profile/screens/button_reorder_screen.dart';
import '../../features/profile/screens/campus_proxy_settings_screen.dart';
import '../../features/profile/screens/data_sync_settings_screen.dart';
import '../../features/profile/screens/help_feedback_screen.dart';
import '../../features/profile/screens/language_settings_screen.dart';
import '../../features/jwxt/screens/jwxt_screen.dart';
import '../../features/profile/screens/notification_settings_screen.dart';
import '../../features/profile/screens/oss_licenses_screen.dart';
import '../../features/profile/screens/personal_info_screen.dart';
import '../../features/profile/screens/privacy_policy_screen.dart';
import '../../features/profile/screens/profile_more_screen.dart';
import '../../features/profile/screens/profile_screen.dart';
import '../../features/profile/screens/settings_screen.dart';
import '../../features/profile/screens/timetable_settings_screen.dart';
import '../../features/profile/screens/timetable_subscription_screen.dart';
import '../../features/profile/screens/user_agreement_screen.dart';
import '../../features/questionnaire/screens/questionnaire_list_screen.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../../features/repairs/screens/repair_form_screen.dart';
import '../../features/repairs/screens/repair_screen.dart';
import '../../features/repairs/services/repair_service.dart';
import '../../features/score/screens/score_screen.dart';
import '../../features/semester_report/screens/semester_report_screen.dart';
import '../../features/sunshine/screens/sunshine_form_screen.dart';
import '../../features/sunshine/screens/sunshine_screen.dart';
import '../../features/timetable/screens/timetable_screen.dart';
import '../../features/workspace/screens/campus_card_recharge_screen.dart';
import '../../features/workspace/screens/classroom_inquiry_screen.dart';
import '../../features/workspace/screens/electricity_recharge_screen.dart';
import '../../features/workspace/screens/hot_water_screen.dart';
import '../../features/workspace/screens/functions_screen.dart';
import '../../features/workspace/screens/payment_code_screen.dart';
import '../../features/workspace/screens/transaction_history_screen.dart';
import '../../features/workspace/screens/vpn_converter_screen.dart';
import '../../features/workspace/screens/webview_detail_screen.dart';
import '../../features/workspace/screens/workspace_screen.dart';
import '../../features/workspace/services/campus_card_service.dart';
import 'app_nav_page_info.dart';
import 'app_page_aliases.dart';
import 'app_page_catalog.dart';

/// 页面路由注册表与界面工厂
class AppRouteRegistry {
  /// 页面清单
  static const Map<String, AppNavPageInfo> pages = appNavPages;

  /// 规格化页面标识
  static String? normalizePageId(String input) {
    final trimmed = input.trim().toLowerCase();
    if (pages.containsKey(trimmed)) return trimmed;
    if (appNavAliases.containsKey(trimmed)) return appNavAliases[trimmed];

    // 去除“页面”、“界面”、“列表”等常见中文后缀尝试二次匹配
    final cleanZh = trimmed
        .replaceAll('页面', '')
        .replaceAll('界面', '')
        .replaceAll('列表', '')
        .trim();
    if (cleanZh.isNotEmpty && appNavAliases.containsKey(cleanZh)) {
      return appNavAliases[cleanZh];
    }

    return null;
  }

  /// 获取页面信息
  static AppNavPageInfo? getPageInfo(String page) {
    final id = normalizePageId(page);
    return id != null ? pages[id] : null;
  }

  /// 获取所有可用页面列表
  static List<AppNavPageInfo> getAllPages() => pages.values.toList();

  /// 实例化对应页面的 Widget
  static Widget? createScreenWidget(
    String pageId, [
    Map<String, dynamic>? params,
  ]) {
    switch (pageId) {
      case 'home':
        return null;
      case 'timetable':
        return const TimetableScreen();
      case 'homework':
        return const HomeworkScreen();
      case 'notice':
        return const NoticeListScreen();
      case 'functions':
        return const FunctionsScreen();
      case 'score':
        return ScoreScreen(
          onOpenJwxtGrades: (ctx) => Navigator.of(ctx).push(
            MaterialPageRoute<void>(
              builder: (_) => const JwxtGradesScreen(),
            ),
          ),
        );
      case 'exam':
        return const ExamScreen();
      case 'empty_classroom':
        return const ClassroomInquiryScreen();
      case 'library':
        return const LibraryHomeScreen();
      case 'library_search':
        final keyword = params?['keyword'] as String?;
        return LibraryBookSearchScreen(initialKeyword: keyword);
      case 'sunshine':
        return const SunshineScreen();
      case 'sunshine_submit':
        return const SunshineFormScreen();
      case 'questionnaire':
        return const QuestionnaireListScreen();
      case 'leave':
        return const LeaveListScreen();
      case 'leave_apply':
        return const LeaveApplyScreen();
      case 'repairs':
        return const RepairScreen();
      case 'repair_form':
        final catalog =
            params?['catalog'] as RepairCatalog? ?? RepairService.catalogs.first;
        final draftOrder = params?['draftOrder'] as RepairOrder?;
        return RepairFormScreen(catalog: catalog, draftOrder: draftOrder);
      case 'payment_code':
        return const PaymentCodeScreen();
      case 'recharge':
        return const CampusCardRechargeScreen();
      case 'electricity_recharge':
        final initialSlot = (params?['initialSlot'] as int?) ?? 0;
        return ElectricityRechargeScreen(initialSlot: initialSlot);
      case 'hot_water':
        return const HotWaterScreen();
      case 'transactions':
        return const TransactionHistoryScreen();
      case 'dormitory':
        return const DormitoryScreen();
      case 'semester_report':
        return const SemesterReportScreen();
      case 'bus':
        return const BusTrackingScreen();
      case 'campus_bus_route':
        return const CampusBusMapScreen();
      case 'campus_notice':
        return const CampusNoticeScreen();
      case 'cs_bus':
        return const WebViewDetailScreen(
          title: '长沙实时公交',
          url: AppConstants.changshaBusUrl,
          showWebBack: true,
          showAppBar: true,
          appBarColor: Color(0xFFF4F4F4),
        );
      case 'vpn':
        return const VpnConverterScreen();
      case 'jwxt':
        return const JwxtScreen();
      case 'email_apply':
        return const EmailApplyScreen();
      case 'deepseek':
        return const DeepSeekScreen();
      case 'xgxt':
        return const WebViewDetailScreen(
          title: '学工系统',
          url: AppConstants.xgxtWapUrl,
          showAppBar: false,
          showWebBack: false,
          appBarColor: Color(0xFF3C8DBC),
        );
      case 'ehall':
        return const EhallHomeScreen();
      case 'ehall_orders':
        return const EhallOrdersScreen();
      case 'gym':
        return const WebViewDetailScreen(
          title: '场馆预约',
          url: AppConstants.gymReservationUrl,
          showWebBack: true,
        );
      case 'physical_test':
        return const WebViewDetailScreen(
          title: '体测预约',
          url: AppConstants.physicalTestReservationUrl,
          showWebBack: true,
        );
      case 'teaching_eval':
        return const WebViewDetailScreen(
          title: '教评系统',
          url: AppConstants.teachingEvalUrl,
          showAppBar: false,
          showWebBack: false,
          appBarColor: Colors.white,
        );
      case 'info_portal':
        return const WebViewDetailScreen(
          title: '更多小程序',
          url: AppConstants.infoPortalUrl,
          homeUrl: AppConstants.infoPortalUrl,
          userAgent: AppConstants.infoPortalUA,
          showAppBar: false,
          showWebBack: false,
          appBarColor: Colors.white,
          allowExternalLinks: true,
        );
      case 'borrowing_records':
        return const LibraryBorrowingRecordsScreen();
      case 'library_reserve_history':
        return const LibraryReserveHistoryScreen();
      case 'campus_card':
        return const WebViewDetailScreen(
          title: '一校通',
          url: CampusCardService.defaultHomeUrl,
          userAgent: AppConstants.campusCardUA,
          showWebBack: false,
          showAppBar: false,
          appBarColor: Color(0xFF008268),
        );
      case 'settings':
        return const SettingsScreen();
      case 'notification_settings':
        return const NotificationSettingsScreen();
      case 'timetable_settings':
        return const TimetableSettingsScreen();
      case 'appearance_settings':
        return const AppearanceSettingsScreen();
      case 'language_settings':
        return const LanguageSettingsScreen();
      case 'ai_settings':
        return const AiSettingsScreen();
      case 'ai_memory':
        return const AiMemoryScreen();
      case 'data_sync_settings':
        return const DataSyncSettingsScreen();
      case 'campus_proxy_settings':
        return const CampusProxySettingsScreen();
      case 'widget_settings':
        return const ButtonReorderScreen(
          title: '桌面小组件设置',
          listType: 'widget',
        );
      case 'button_reorder':
        return ButtonReorderScreen(
          title: (params?['title'] as String?) ?? '首页按键排序',
          listType: (params?['listType'] as String?) ?? 'home',
        );
      case 'timetable_subscription':
        return const TimetableSubscriptionScreen();
      case 'about':
        return const AboutScreen();
      case 'oss_licenses':
        return const OssLicensesScreen();
      case 'user_agreement':
        return const UserAgreementScreen();
      case 'privacy_policy':
        return const PrivacyPolicyScreen();
      case 'help_feedback':
        return const HelpFeedbackScreen();
      case 'profile':
        return const ProfileScreen();
      case 'profile_info':
        return const PersonalInfoScreen();
      case 'profile_more':
        return const ProfileMoreScreen();
      case 'login':
        return const LoginScreen();
      case 'workspace':
        return const WorkspaceScreen();
      default:
        return null;
    }
  }
}
