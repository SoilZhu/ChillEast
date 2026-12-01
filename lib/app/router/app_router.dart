import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/state/auth_state.dart';
import '../../features/home/screens/home_screen.dart';
import '../../features/home/screens/main_scaffold.dart';
import '../../features/homework/screens/homework_screen.dart';
import '../../features/notice/screens/notice_list_screen.dart';
import '../../features/onboarding/screens/onboarding_screen.dart';
import '../../features/timetable/screens/timetable_screen.dart';
import '../../features/workspace/screens/functions_screen.dart';
import 'app_navigator.dart';

/// 监听认证状态变化以触发 GoRouter redirect 刷新
class _AuthRouterRefreshNotifier extends ChangeNotifier {
  _AuthRouterRefreshNotifier(Ref ref) {
    _subscription = ref.listen<AuthState>(
      authStateProvider,
      (_, __) => notifyListeners(),
    );
  }

  late final ProviderSubscription<AuthState> _subscription;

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
        if (location == '/onboarding' || location == '/login') {
          return null;
        }
        return '/onboarding';
      }

      if (location == '/splash' || location == '/onboarding') {
        return '/home';
      }

      return null;
    },
    routes: [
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
          builder: (context, state) {
            final extra = state.extra;
            final params = extra is Map<String, dynamic>
                ? extra
                : (state.uri.queryParameters.isNotEmpty
                    ? Map<String, dynamic>.from(state.uri.queryParameters)
                    : null);
            return AppRouteRegistry.createScreenWidget(page.id, params) ??
                const SizedBox.shrink();
          },
        ),
    ],
  );
});
