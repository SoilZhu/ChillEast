import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../app/router/app_navigator.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../../core/utils/location_helper.dart';
import '../../campus_bus/screens/campus_bus_map_screen.dart';
import '../../home/screens/bus_tracking_screen.dart';
import '../../leave/screens/leave_list_screen.dart';
import '../../library/screens/library_home_screen.dart';
import '../../questionnaire/screens/questionnaire_list_screen.dart';
import '../../repairs/screens/repair_screen.dart';
import '../../score/screens/score_screen.dart';
import '../../sunshine/screens/sunshine_screen.dart';
import '../../workspace/screens/classroom_inquiry_screen.dart';
import '../../workspace/screens/campus_card_recharge_screen.dart';
import '../../workspace/screens/electricity_recharge_screen.dart';
import '../../workspace/screens/payment_code_screen.dart';
import '../../workspace/screens/vpn_converter_screen.dart';
import '../../workspace/screens/webview_detail_screen.dart';
import '../../workspace/services/campus_card_service.dart';
import '../../dormitory/screens/dormitory_screen.dart';
import '../../exam/screens/exam_screen.dart';

/// 小组件快捷入口路由：与首页快捷功能同款跳转逻辑，供首页与桌面小组件点击复用。
Future<void> openFunctionById(
  BuildContext context,
  WidgetRef ref,
  String id, {
  void Function(Widget screen, String id)? onNavigate,
}) async {
  final authState = ref.read(authStateProvider);
  final isLoggedIn = authState.status == AuthStatus.authenticated;

  void navigate(Widget screen) {
    if (onNavigate != null) {
      onNavigate(screen, id);
    } else {
      final routeId = id == 'ele_recharge' ? 'electricity_recharge' : id;
      AppNavigator.push(
        context,
        '/$routeId',
        fallbackBuilder: (_) => screen,
      );
    }
  }

  void requireLogin(Widget Function() buildScreen) {
    if (isLoggedIn) {
      navigate(buildScreen());
    } else {
      _showLoginDialog(context, ref);
    }
  }

  switch (id) {
    case 'payment_code':
      requireLogin(() => const PaymentCodeScreen());
      break;
    case 'recharge':
      requireLogin(() => const CampusCardRechargeScreen());
      break;
    case 'ele_recharge':
      requireLogin(() => const ElectricityRechargeScreen());
      break;
    case 'library':
      requireLogin(() => const LibraryHomeScreen());
      break;
    case 'empty_classroom':
      requireLogin(() => const ClassroomInquiryScreen());
      break;
    case 'xgxt':
      requireLogin(
        () => WebViewDetailScreen(
          title: context.l10n.funcXgxt,
          url: AppConstants.xgxtWapUrl,
          showAppBar: false,
          showWebBack: false,
          appBarColor: const Color(0xFF3C8DBC),
        ),
      );
      break;
    case 'sunshine':
      requireLogin(() => const SunshineScreen());
      break;
    case 'questionnaire':
      requireLogin(() => const QuestionnaireListScreen());
      break;
    case 'leave':
      requireLogin(() => const LeaveListScreen());
      break;
    case 'repairs':
      requireLogin(() => const RepairScreen());
      break;
    case 'dormitory':
      requireLogin(() => const DormitoryScreen());
      break;
    case 'ehall':
      requireLogin(
        () => WebViewDetailScreen(
          title: context.l10n.funcEhall,
          url: AppConstants.ehallUrl,
          userAgent: AppConstants.ehallUA,
          showAppBar: false,
          showWebBack: false,
          appBarColor: const Color(0xFF1E88E5),
        ),
      );
      break;
    case 'info_portal':
      requireLogin(
        () => WebViewDetailScreen(
          title: context.l10n.funcInfoPortal,
          url: AppConstants.infoPortalUrl,
          homeUrl: AppConstants.infoPortalUrl,
          userAgent: AppConstants.infoPortalUA,
          showAppBar: false,
          showWebBack: false,
          appBarColor: Colors.white,
          allowExternalLinks: true,
        ),
      );
      break;
    case 'gym':
      requireLogin(
        () => WebViewDetailScreen(
          title: context.l10n.funcGym,
          url: AppConstants.gymReservationUrl,
          showWebBack: true,
        ),
      );
      break;
    case 'physical_test':
      requireLogin(
        () => WebViewDetailScreen(
          title: context.l10n.funcPhysicalTest,
          url: AppConstants.physicalTestReservationUrl,
          showWebBack: true,
        ),
      );
      break;
    case 'teaching_eval':
      requireLogin(
        () => WebViewDetailScreen(
          title: context.l10n.funcTeachingEval,
          url: AppConstants.teachingEvalUrl,
          showAppBar: false,
          showWebBack: false,
          appBarColor: Colors.white,
        ),
      );
      break;
    case 'score':
      requireLogin(() => const ScoreScreen());
      break;
    case 'exam':
      navigate(const ExamScreen());
      break;
    case 'vpn':
      navigate(const VpnConverterScreen());
      break;
    case 'campus_card':
      if (isLoggedIn) {
        await [Permission.camera, Permission.photos, Permission.storage]
            .request();
        final service = ref.read(campusCardServiceProvider);
        final url = service.getCampusCardHomeUrl();

        if (!context.mounted) return;
        navigate(
          WebViewDetailScreen(
            title: context.l10n.funcCampusCard,
            url: url,
            userAgent: AppConstants.campusCardUA,
            showWebBack: false,
            showAppBar: false,
            appBarColor: const Color(0xFF008268),
          ),
        );
      } else {
        _showLoginDialog(context, ref);
      }
      break;
    case 'bus':
      navigate(const BusTrackingScreen());
      break;
    case 'campus_bus_route':
      navigate(const CampusBusMapScreen());
      break;
    case 'cs_bus':
      final hasPermission = await LocationHelper.requestPermission();
      if (hasPermission) {
        if (!context.mounted) return;
        navigate(
          WebViewDetailScreen(
            title: context.l10n.funcCsBus,
            url: AppConstants.changshaBusUrl,
            showWebBack: true,
            showAppBar: true,
            appBarColor: const Color(0xFFF4F4F4),
          ),
        );
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.l10n.needLocationForBus),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
      break;
  }
}

void _showLoginDialog(BuildContext context, WidgetRef ref) {
  if (ref.read(authStateProvider).status == AuthStatus.authenticating) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.loggingInWait),
        behavior: SnackBarBehavior.floating,
      ),
    );
    return;
  }
  context.push('/login');
}
