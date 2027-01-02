import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/plugins/scan_router.dart';
import '../../core/state/auth_state.dart';
import '../../core/utils/l10n_extension.dart';
import '../../core/utils/route_utils.dart';
import '../../core/widgets/update_screen.dart';
import '../../features/cloudisk/screens/cloud_sync_prompt_screen.dart';
import '../../features/ehall/screens/ehall_order_detail_screen.dart';
import '../../features/home/screens/home_screen.dart';
import '../../features/home/screens/main_scaffold.dart';
import '../../features/homework/screens/homework_screen.dart';
import '../../features/leave/models/leave_models.dart';
import '../../features/leave/screens/leave_detail_screen.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../../features/library/models/library_models.dart';
import '../../features/library/screens/library_book_detail_screen.dart';
import '../../features/library/screens/library_quick_reserve_screen.dart';
import '../../features/library/screens/library_room_screen.dart';
import '../../features/library/screens/library_seat_screen.dart';
import '../../features/notice/screens/notice_detail_screen.dart';
import '../../features/notice/screens/notice_list_screen.dart';
import '../../features/notice/screens/notice_sender_screen.dart';
import '../../features/onboarding/screens/onboarding_screen.dart';
import '../../features/plugins/screens/plugin_discover_screen.dart';
import '../../features/plugins/screens/plugin_manager_screen.dart';
import '../../features/plugins/screens/plugin_runtime_screen.dart';
import '../../features/profile/widgets/legal_document_view.dart';
import '../../features/questionnaire/models/questionnaire_models.dart';
import '../../features/questionnaire/screens/questionnaire_detail_screen.dart';
import '../../features/repairs/screens/repair_detail_screen.dart';
import '../../features/sunshine/models/sunshine_models.dart';
import '../../features/sunshine/screens/sunshine_detail_screen.dart';
import '../../features/timetable/screens/timetable_screen.dart';
import '../../features/timetable/screens/timetable_sync_prompt_screen.dart';
import '../../features/timetable/widgets/download_timetable_screen.dart';
import '../../features/workspace/screens/functions_screen.dart';
import '../../features/workspace/screens/scanner_screen.dart';
import '../../features/workspace/screens/webview_detail_screen.dart';
import 'app_navigator.dart';

const Map<String, String> _routeAliases = {
  'ele_recharge': 'electricity_recharge',
  'language': 'language_settings',
  'agent': 'ai_settings',
  'appearance': 'appearance_settings',
  'widget': 'widget_settings',
  'notification': 'notification_settings',
  'data_sync': 'data_sync_settings',
};

Page<void> _buildRegistryPage(GoRouterState state, String pageId) {
  final extra = state.extra;
  final params = extra is Map<String, dynamic>
      ? extra
      : (state.uri.queryParameters.isNotEmpty
          ? Map<String, dynamic>.from(state.uri.queryParameters)
          : null);
  final child = AppRouteRegistry.createScreenWidget(pageId, params) ??
      const SizedBox.shrink();
  return buildSlideHorizontalPage(
    key: state.pageKey,
    child: child,
  );
}

typedef _AuthRedirectGate = ({bool isBootstrapping, bool hasAccount});

/// 监听认证状态中影响重定向的字段变化，避免后台状态更新触发 GoRouter 重建栈。
class _AuthRouterRefreshNotifier extends ChangeNotifier {
  _AuthRouterRefreshNotifier(Ref ref) {
    _subscription = ref.listen<_AuthRedirectGate>(
      authStateProvider.select(
        (auth) => (
          isBootstrapping:
              !auth.isInitialized && auth.status == AuthStatus.authenticating,
          hasAccount: auth.hasAccount,
        ),
      ),
      (previous, next) {
        if (previous != next) notifyListeners();
      },
    );
  }

  late final ProviderSubscription<_AuthRedirectGate> _subscription;

  @override
  void dispose() {
    _subscription.close();
    super.dispose();
  }
}

/// 全局 GoRouter Provider
final goRouterProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _AuthRouterRefreshNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    navigatorKey: AppNavigator.navigatorKey,
    initialLocation: '/home',
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authStateProvider);
      final location = state.matchedLocation;

      if (!authState.isInitialized &&
          authState.status == AuthStatus.authenticating) {
        return location == '/splash' ? null : '/splash';
      }

      if (!authState.hasAccount) {
        if (location == '/onboarding' ||
            location == '/login' ||
            location == '/user_agreement' ||
            location == '/privacy_policy' ||
            location == '/forgot_password') {
          return null;
        }
        return '/onboarding';
      }

      if (location == '/' || location == '/splash' || location == '/onboarding') {
        return '/home';
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/',
        redirect: (_, __) => '/home',
      ),
      GoRoute(
        path: '/splash',
        name: 'splash',
        builder: (context, state) => ColoredBox(
          color: Theme.of(context).scaffoldBackgroundColor,
        ),
      ),
      GoRoute(
        path: '/onboarding',
        name: 'onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/forgot_password',
        name: 'forgot_password',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) => buildSlideHorizontalPage(
          key: state.pageKey,
          child: LegalDocumentView(
            title: context.l10n.forgotPassword,
            url: 'https://sso.hunau.edu.cn/authn/reset_pwd.html',
          ),
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                name: 'home',
                builder: (context, state) => HomeScreen(
                  onNavigateToTab: (index) =>
                      StatefulNavigationShell.of(context).goBranch(index),
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/timetable',
                name: 'timetable',
                builder: (context, state) => const TimetableScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/homework',
                name: 'homework',
                builder: (context, state) => const HomeworkScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/notice',
                name: 'notice',
                builder: (context, state) => const NoticeListScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/functions',
                name: 'functions',
                builder: (context, state) => const FunctionsScreen(),
              ),
            ],
          ),
        ],
      ),
      for (final page in AppRouteRegistry.pages.values.where((p) => !p.isTab))
        GoRoute(
          path: '/${page.id}',
          name: page.id,
          parentNavigatorKey: AppNavigator.navigatorKey,
          pageBuilder: (context, state) => _buildRegistryPage(state, page.id),
        ),
      GoRoute(
        path: '/cloud_sync_prompt',
        name: 'cloud_sync_prompt',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) => buildSlideUpPage(
          key: state.pageKey,
          fullscreenDialog: true,
          child: const CloudSyncPromptScreen(),
        ),
      ),
      GoRoute(
        path: '/timetable_sync_prompt',
        name: 'timetable_sync_prompt',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) => buildSlideUpPage(
          key: state.pageKey,
          child: TimetableSyncPromptScreen(
            onSkip: state.extra as VoidCallback?,
          ),
        ),
      ),
      GoRoute(
        path: '/download_timetable',
        name: 'download_timetable',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) => buildSlideHorizontalPage(
          key: state.pageKey,
          child: const DownloadTimetableScreen(),
        ),
      ),
      GoRoute(
        path: '/update',
        name: 'update',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) {
          final args = state.extra as Map<String, dynamic>;
          return buildSlideUpPage(
            key: state.pageKey,
            child: UpdateScreen(
              version: args['version'] as String,
              releaseNotes: args['releaseNotes'] as String,
              downloadUrl: args['downloadUrl'] as String,
              isForceUpdate: (args['isForceUpdate'] as bool?) ?? false,
            ),
          );
        },
      ),
      GoRoute(
        path: '/webview',
        name: 'webview',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) {
          final extra = state.extra;
          if (extra is WebViewDetailScreen) {
            return buildSlideHorizontalPage(
              key: state.pageKey,
              child: extra,
            );
          }
          final args = extra as Map<String, dynamic>;
          return buildSlideHorizontalPage(
            key: state.pageKey,
            child: WebViewDetailScreen(
              title: args['title'] as String,
              url: args['url'] as String,
              homeUrl: args['homeUrl'] as String?,
              userAgent: args['userAgent'] as String?,
              showAppBar: (args['showAppBar'] as bool?) ?? true,
              showWebBack: (args['showWebBack'] as bool?) ?? false,
              appBarColor: args['appBarColor'] as Color?,
              allowExternalLinks: (args['allowExternalLinks'] as bool?) ?? false,
              enableWanxiaoBleBridge:
                  (args['enableWanxiaoBleBridge'] as bool?) ?? false,
            ),
          );
        },
      ),
      GoRoute(
        path: '/scanner',
        name: 'scanner',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) {
          final dispatchMode = state.uri.queryParameters['dispatch'] == '1';
          return buildSlideHorizontalPage<String>(
            key: state.pageKey,
            child: ScannerScreen(dispatchMode: dispatchMode),
          );
        },
      ),
      GoRoute(
        path: '/plugins',
        name: 'plugins',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) => buildSlideHorizontalPage(
          key: state.pageKey,
          child: const PluginManagerScreen(),
        ),
      ),
      GoRoute(
        path: '/plugin_discover',
        name: 'plugin_discover',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) => buildSlideHorizontalPage(
          key: state.pageKey,
          child: const PluginDiscoverScreen(),
        ),
      ),
      GoRoute(
        path: '/plugin_runtime',
        name: 'plugin_runtime',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) {
          final args = state.extra as Map<String, dynamic>? ?? const {};
          return buildSlideHorizontalPage(
            key: state.pageKey,
            child: PluginRuntimeScreen(
              pluginId: args['pluginId'] as String? ?? '',
              initialScanPayload: args['scanPayload'] as ScanPayload?,
            ),
          );
        },
      ),
      GoRoute(
        path: '/notice_sender',
        name: 'notice_sender',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) {
          final args = state.extra as ({String groupKey, String senderName});
          return buildSlideHorizontalPage(
            key: state.pageKey,
            child: NoticeSenderScreen(
              groupKey: args.groupKey,
              fallbackSenderName: args.senderName,
            ),
          );
        },
      ),
      GoRoute(
        path: '/notice_detail',
        name: 'notice_detail',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) => buildSlideHorizontalPage(
          key: state.pageKey,
          child: NoticeDetailScreen(noticeId: state.extra as String),
        ),
      ),
      GoRoute(
        path: '/leave_detail',
        name: 'leave_detail',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) => buildSlideUpPage<bool>(
          key: state.pageKey,
          child: LeaveDetailScreen(item: state.extra as LeaveRecord),
        ),
      ),
      GoRoute(
        path: '/sunshine_detail',
        name: 'sunshine_detail',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) {
          final args = state.extra as Map<String, dynamic>;
          return buildSlideUpPage(
            key: state.pageKey,
            child: SunshineDetailScreen(
              id: args['id'] as String,
              initialLetter: args['initialLetter'] as SunshineLetter?,
              initialDetail: args['initialDetail'] as SunshineTicketDetail?,
            ),
          );
        },
      ),
      GoRoute(
        path: '/repair_detail',
        name: 'repair_detail',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) => buildSlideUpPage(
          key: state.pageKey,
          child: RepairDetailScreen(order: state.extra as RepairOrder),
        ),
      ),
      GoRoute(
        path: '/ehall_order_detail',
        name: 'ehall_order_detail',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) {
          final order = state.extra as EhallOrderItem;
          return buildSlideUpPage(
            key: state.pageKey,
            child: EhallOrderDetailScreen(
              orderId: order.id,
              orderType: order.type,
              processInstanceId: order.processInstanceId,
              fallbackTitle: order.title.isNotEmpty
                  ? order.title
                  : order.serviceCatalogName,
            ),
          );
        },
      ),
      GoRoute(
        path: '/questionnaire_detail',
        name: 'questionnaire_detail',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) => buildSlideUpPage<bool>(
          key: state.pageKey,
          child: QuestionnaireDetailScreen(
            item: state.extra as QuestionnaireItem,
          ),
        ),
      ),
      GoRoute(
        path: '/library_quick_reserve',
        name: 'library_quick_reserve',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) => buildSlideUpPage(
          key: state.pageKey,
          child: const LibraryQuickReserveScreen(),
        ),
      ),
      GoRoute(
        path: '/library_room',
        name: 'library_room',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) => buildSlideUpPage(
          key: state.pageKey,
          child: const LibraryRoomScreen(),
        ),
      ),
      GoRoute(
        path: '/library_seat',
        name: 'library_seat',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) {
          final args = state.extra as Map<String, dynamic>;
          return buildSlideUpPage(
            key: state.pageKey,
            child: LibrarySeatScreen(
              room: args['room'] as LibraryRoomModel,
              day: args['day'] as String,
              initialStartTime: args['initialStartTime'] as String?,
              initialEndTime: args['initialEndTime'] as String?,
            ),
          );
        },
      ),
      GoRoute(
        path: '/library_book_detail',
        name: 'library_book_detail',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) => buildSlideUpPage(
          key: state.pageKey,
          child: LibraryBookDetailScreen(book: state.extra as LibraryBook),
        ),
      ),
      for (final entry in _routeAliases.entries)
        GoRoute(
          path: '/${entry.key}',
          name: entry.key,
          parentNavigatorKey: AppNavigator.navigatorKey,
          pageBuilder: (context, state) =>
              _buildRegistryPage(state, entry.value),
        ),
      GoRoute(
        path: '/_screen',
        name: '_screen',
        parentNavigatorKey: AppNavigator.navigatorKey,
        pageBuilder: (context, state) => buildSlideHorizontalPage(
          key: state.pageKey,
          child: (state.extra as Widget?) ?? const SizedBox.shrink(),
        ),
      ),
    ],
  );
});
