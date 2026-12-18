import 'package:ChillEast/app/router/app_navigator.dart';
import 'package:ChillEast/app/router/app_router.dart';
import 'package:ChillEast/core/state/auth_state.dart';
import 'package:ChillEast/core/utils/route_utils.dart';
import 'package:ChillEast/features/campus_notice/models/campus_notice_models.dart';
import 'package:ChillEast/features/campus_notice/screens/campus_notice_screen.dart';
import 'package:ChillEast/features/campus_notice/services/campus_notice_service.dart';
import 'package:ChillEast/features/workspace/providers/workspace_functions_provider.dart';
import 'package:ChillEast/features/workspace/screens/functions_screen.dart';
import 'package:ChillEast/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeCampusNoticeService extends CampusNoticeService {
  @override
  Future<CampusNoticeFeedPage> fetchFeed({
    required CampusNoticeGroup group,
    String? slug,
    int page = 1,
    int limit = 40,
  }) async {
    return CampusNoticeFeedPage(
      title: '公告与活动',
      group: group,
      slug: slug,
      updatedAt: '2026-12-18',
      page: 1,
      limit: 40,
      total: 1,
      totalPages: 1,
      items: const [
        CampusNoticeItem(
          id: '1',
          site: 'jwc',
          siteName: '教务处',
          title: '测试公告',
          url: 'https://example.com/1',
          fullUrl: 'https://example.com/full/1',
          date: '2026-12-18',
          timestamp: 0,
          attachment: false,
        ),
      ],
    );
  }

  @override
  Future<List<CampusNoticeSource>> fetchSources() async => const [];

  @override
  Future<String> fetchFulltextBody(String fullUrl) async => '<p>正文</p>';
}

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(this._initialState);

  final AuthState _initialState;

  @override
  AuthState build() => _initialState;

  void emitState(AuthState next) {
    state = next;
  }
}

void main() {
  testWidgets(
      'mobile FunctionsScreen can open another feature after returning from campus_notice even when router refreshes',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final refresh = ValueNotifier<int>(0);
    addTearDown(refresh.dispose);

    final router = GoRouter(
      navigatorKey: AppNavigator.navigatorKey,
      initialLocation: '/functions',
      refreshListenable: refresh,
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, navigationShell) => Scaffold(
            body: navigationShell,
          ),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/functions',
                  builder: (_, __) => const FunctionsScreen(),
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: '/campus_notice',
          parentNavigatorKey: AppNavigator.navigatorKey,
          pageBuilder: (context, state) => buildSlideHorizontalPage(
            key: state.pageKey,
            child: const CampusNoticeScreen(),
          ),
        ),
        GoRoute(
          path: '/exam',
          parentNavigatorKey: AppNavigator.navigatorKey,
          pageBuilder: (context, state) => buildSlideHorizontalPage(
            key: state.pageKey,
            child: const Scaffold(body: Center(child: Text('ExamPage'))),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          campusNoticeServiceProvider
              .overrideWithValue(_FakeCampusNoticeService()),
          workspaceFunctionsConfigProvider.overrideWithValue(
            const WorkspaceFunctionsConfig(
              functionItems: [
                WorkspaceFunctionItem(
                  id: 'campus_notice',
                  label: '公告与活动',
                  icon: Icons.campaign_outlined,
                  color: Colors.teal,
                ),
                WorkspaceFunctionItem(
                  id: 'exam',
                  label: '考试安排',
                  icon: Icons.event_note,
                  color: Colors.blue,
                ),
              ],
              functionGroupOrder: ['groupLife'],
              groups: [
                WorkspaceFunctionGroup(
                  titleKey: 'groupLife',
                  ids: ['campus_notice', 'exam'],
                ),
              ],
            ),
          ),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Open campus_notice
    await tester.tap(find.text('公告与活动'));
    await tester.pumpAndSettle();
    expect(find.byType(CampusNoticeScreen), findsOneWidget);

    // 2. Simulate router refreshListenable firing while on pushed route
    refresh.value++;
    await tester.pumpAndSettle();

    // 3. Open detail and pop back twice to FunctionsScreen
    await tester.tap(find.text('测试公告'));
    await tester.pumpAndSettle();
    expect(find.text('公告详情'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(CampusNoticeScreen), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(FunctionsScreen), findsOneWidget);

    // 4. Open another feature immediately after returning
    await tester.tap(find.text('考试安排'));
    await tester.pumpAndSettle();
    expect(find.text('ExamPage'), findsOneWidget);
  });

  testWidgets(
      'goRouterProvider does not orphan context.push future on non-redirect auth state updates',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final authNotifier = _TestAuthNotifier(
      const AuthState(
        isInitialized: true,
        status: AuthStatus.authenticated,
        username: '20230001',
      ),
    );

    final container = ProviderContainer(
      overrides: [
        authStateProvider.overrideWith(() => authNotifier),
        campusNoticeServiceProvider
            .overrideWithValue(_FakeCampusNoticeService()),
      ],
    );
    addTearDown(container.dispose);

    final router = container.read(goRouterProvider);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    var pushCompleted = false;
    router.push<void>('/campus_notice').then((_) {
      pushCompleted = true;
    });
    await tester.pumpAndSettle();
    expect(find.byType(CampusNoticeScreen), findsOneWidget);

    // Background auth update that keeps hasAccount=true and isBootstrapping=false
    authNotifier.emitState(
      const AuthState(
        isInitialized: true,
        status: AuthStatus.authenticating,
        username: '20230001',
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(milliseconds: 300));
    expect(pushCompleted, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  });
}
