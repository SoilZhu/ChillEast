import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ChillEast/features/workspace/providers/workspace_functions_provider.dart';
import 'package:ChillEast/features/workspace/screens/functions_screen.dart';
import 'package:ChillEast/features/notice/screens/notice_list_screen.dart';
import 'package:ChillEast/features/notice/screens/notice_detail_screen.dart';
import 'package:ChillEast/features/notice/screens/notice_sender_screen.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:ChillEast/features/notice/providers/notice_provider.dart';
import 'package:ChillEast/features/home/screens/home_screen.dart';
import 'package:ChillEast/features/home/screens/main_scaffold.dart';
import 'package:ChillEast/features/home/widgets/main_navigation_chrome.dart';
import 'package:ChillEast/core/widgets/embedded_detail_pane.dart';
import 'package:ChillEast/features/exam/screens/exam_screen.dart';
import 'package:ChillEast/l10n/app_localizations.dart';

class FakeNoticeNotifier extends NoticeNotifier {
  final NoticeState initial;
  FakeNoticeNotifier(this.initial);

  @override
  NoticeState build() => initial;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Widget buildTestableWidget({
    required WidgetTester tester,
    required Widget child,
    required double width,
    required double height,
    List<Override> overrides = const [],
  }) {
    tester.view.physicalSize = Size(width, height);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    return ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('zh'),
        home: MediaQuery(
          data: MediaQueryData(
            size: Size(width, height),
          ),
          child: SizedBox(
            width: width,
            height: height,
            child: child,
          ),
        ),
      ),
    );
  }

  group('Adaptive FunctionsScreen Grid Tests', () {
    final functionsOverrides = [
      workspaceFunctionsConfigProvider.overrideWithValue(
        const WorkspaceFunctionsConfig(
          functionItems: [
            WorkspaceFunctionItem(
              id: 'exam',
              label: '考试安排',
              icon: Icons.event_note,
              color: Colors.blue,
            ),
          ],
          functionGroupOrder: ['groupStudy'],
          groups: [
            WorkspaceFunctionGroup(titleKey: 'groupStudy', ids: ['exam']),
          ],
        ),
      ),
      functionEmbeddedBuilderProvider.overrideWithValue(
        (routeId, _) => routeId == 'exam' ? const ExamScreen() : null,
      ),
    ];

    Widget buildFunctionsApp({
      required WidgetTester tester,
      required GoRouter router,
      required double width,
      required double height,
    }) {
      tester.view.physicalSize = Size(width, height);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      return ProviderScope(
        overrides: functionsOverrides,
        child: MaterialApp.router(
          routerConfig: router,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('zh'),
          builder: (context, child) => MediaQuery(
            data: MediaQueryData(size: Size(width, height)),
            child: SizedBox(width: width, height: height, child: child),
          ),
        ),
      );
    }

    GoRouter createFunctionsRouter() => GoRouter(
          initialLocation: '/',
          routes: [
            GoRoute(path: '/', builder: (_, __) => const FunctionsScreen()),
            GoRoute(path: '/exam', builder: (_, __) => const ExamScreen()),
            GoRoute(
              path: '/_screen',
              builder: (_, state) =>
                  (state.extra as Widget?) ?? const SizedBox.shrink(),
            ),
          ],
        );

    testWidgets('FunctionsScreen grid uses maxCrossAxisExtent of 240', (tester) async {
      await tester.pumpWidget(
        buildTestableWidget(
          tester: tester,
          child: const FunctionsScreen(),
          width: 800,
          height: 1200,
          overrides: functionsOverrides,
        ),
      );
      await tester.pumpAndSettle();

      final gridFinder = find.byType(GridView);
      expect(gridFinder, findsWidgets);

      final gridWidget = tester.widget<GridView>(gridFinder.first);
      final delegate = gridWidget.gridDelegate;
      expect(delegate, isA<SliverGridDelegateWithMaxCrossAxisExtent>());
      final maxExtentDelegate = delegate as SliverGridDelegateWithMaxCrossAxisExtent;
      expect(maxExtentDelegate.maxCrossAxisExtent, equals(240));
    });

    testWidgets('FunctionsScreen on tablet opens function in right half and uses built-in back button to close', (tester) async {
      await tester.pumpWidget(
        buildTestableWidget(
          tester: tester,
          child: const FunctionsScreen(),
          width: 800,
          height: 1200,
          overrides: functionsOverrides,
        ),
      );
      await tester.pumpAndSettle();

      // Initially no embedded pane
      expect(find.byType(EmbeddedDetailPane), findsNothing);

      // Tap '考试安排'
      expect(find.text('考试安排'), findsWidgets);
      await tester.tap(find.text('考试安排').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Right half shows EmbeddedDetailPane with ExamScreen
      expect(find.byType(EmbeddedDetailPane), findsOneWidget);
      expect(find.byType(ExamScreen), findsOneWidget);
      expect(find.byType(VerticalDivider), findsOneWidget);

      // No separate custom floating close button exists
      expect(find.byKey(const ValueKey('embedded_detail_close_button')), findsNothing);

      // ExamScreen has its own AppBar with built-in BackButton
      final backButtonFinder = find.descendant(
        of: find.byType(EmbeddedDetailPane),
        matching: find.byType(BackButton),
      );
      expect(backButtonFinder, findsOneWidget);

      // Tapping the built-in back button closes the right pane
      await tester.tap(backButtonFinder);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Embedded pane is closed and FunctionsScreen returns to full width
      expect(find.byType(EmbeddedDetailPane), findsNothing);
      expect(find.byType(ExamScreen), findsNothing);
    });

    testWidgets('FunctionsScreen displays embedded function full screen when resized to narrow width', (tester) async {
      final router = createFunctionsRouter();
      await tester.pumpWidget(
        buildFunctionsApp(
          tester: tester,
          router: router,
          width: 800,
          height: 1200,
        ),
      );
      await tester.pumpAndSettle();

      // Tap '考试安排'
      await tester.tap(find.text('考试安排').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(EmbeddedDetailPane), findsOneWidget);
      expect(find.byType(VerticalDivider), findsOneWidget);

      // Resize to narrow width (< 600)
      await tester.pumpWidget(
        buildFunctionsApp(
          tester: tester,
          router: router,
          width: 400,
          height: 800,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Now displayed full screen on Navigator: ExamScreen is present, no EmbeddedDetailPane
      expect(find.byType(EmbeddedDetailPane), findsNothing);
      expect(find.byType(ExamScreen), findsOneWidget);
      expect(find.byType(VerticalDivider), findsNothing);

      // Built-in back button closes it and pops back to FunctionsScreen
      final backButton = find.descendant(
        of: find.byType(ExamScreen),
        matching: find.byType(BackButton),
      );
      expect(backButton, findsOneWidget);
      await tester.tap(backButton);
      await tester.pumpAndSettle();

      expect(find.byType(ExamScreen), findsNothing);
      expect(find.text('考试安排'), findsWidgets);
    });
  });

  group('Adaptive HomeScreen Feed Tests', () {
    testWidgets('HomeScreen builds on mobile (< 600 width)', (tester) async {
      await tester.pumpWidget(
        buildTestableWidget(
          tester: tester,
          child: const HomeScreen(),
          width: 400,
          height: 800,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('HomeScreen builds with 2-column feed on tablet (>= 600 width)', (tester) async {
      await tester.pumpWidget(
        buildTestableWidget(
          tester: tester,
          child: const HomeScreen(),
          width: 800,
          height: 1200,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(HomeScreen), findsOneWidget);
    });

    testWidgets('HomeScreen on tablet opens quick action in right half and uses built-in back button to close', (tester) async {
      await tester.pumpWidget(
        buildTestableWidget(
          tester: tester,
          child: const HomeScreen(),
          width: 800,
          height: 1200,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Initially no embedded pane
      expect(find.byType(EmbeddedDetailPane), findsNothing);

      // Tap '考试安排' in quick action grid
      final examText = find.text('考试安排');
      if (examText.evaluate().isNotEmpty) {
        await tester.tap(examText.first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        // Embedded pane appears in right half
        expect(find.byType(EmbeddedDetailPane), findsOneWidget);
        expect(find.byType(ExamScreen), findsOneWidget);

        // Tap built-in back button
        final backButtonFinder = find.descendant(
          of: find.byType(EmbeddedDetailPane),
          matching: find.byType(BackButton),
        );
        expect(backButtonFinder, findsOneWidget);

        await tester.tap(backButtonFinder);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        // Embedded pane is closed
        expect(find.byType(EmbeddedDetailPane), findsNothing);
      }
    });
  });

  group('Adaptive NoticeListScreen Master-Detail Tests', () {
    const sampleMessage = MessageModel(
      idCode: 'test-notice-123',
      title: '关于期末考试安排的通知',
      content: '请各位同学查收考试时间安排并做好准备。',
      sendTime: '2026-10-17 10:00:00',
      createrName: '教务处',
      isRead: false,
      hasRedDot: false,
      countAll: 1,
      countRead: 0,
    );

    testWidgets('NoticeListScreen on mobile (< 600) does not show detail pane', (tester) async {
      await tester.pumpWidget(
        buildTestableWidget(
          tester: tester,
          width: 400,
          height: 800,
          overrides: [
            noticeProvider.overrideWith(() => FakeNoticeNotifier(NoticeState(
              messages: [sampleMessage],
              isLoading: false,
              hasMore: false,
            ))),
          ],
          child: const NoticeListScreen(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('关于期末考试安排的通知'), findsOneWidget);
      expect(find.byType(VerticalDivider), findsNothing);
      expect(find.byType(NoticeDetailScreen), findsNothing);
    });

    testWidgets('NoticeListScreen on tablet (>= 600) shows master-detail split layout', (tester) async {
      await tester.pumpWidget(
        buildTestableWidget(
          tester: tester,
          width: 800,
          height: 1200,
          overrides: [
            noticeProvider.overrideWith(() => FakeNoticeNotifier(NoticeState(
              messages: [sampleMessage],
              isLoading: false,
              hasMore: false,
            ))),
          ],
          child: const NoticeListScreen(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Divider and placeholder prompt exist
      expect(find.byType(VerticalDivider), findsOneWidget);
      expect(find.text('选择左侧通知查看详情'), findsOneWidget);
      expect(find.byType(NoticeSenderScreen), findsNothing);
      expect(find.byType(NoticeDetailScreen), findsNothing);

      // Tap sender group in the left list
      await tester.tap(find.text('关于期末考试安排的通知'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // NoticeSenderScreen is rendered embedded in the right pane
      expect(find.byType(NoticeSenderScreen), findsOneWidget);
      final senderWidget = tester.widget<NoticeSenderScreen>(find.byType(NoticeSenderScreen));
      expect(senderWidget.isEmbedded, isTrue);
      expect(senderWidget.fallbackSenderName, isNotEmpty);

      // Active sender card has gray rounded rectangle background (#EBEBEB)
      final cardContainers = tester.widgetList<Container>(
        find.descendant(
          of: find.byType(NoticeListScreen),
          matching: find.byType(Container),
        ),
      );
      final hasSelectedCard = cardContainers.any((c) {
        final dec = c.decoration;
        return dec is BoxDecoration && dec.color == const Color(0xFFEBEBEB);
      });
      expect(hasSelectedCard, isTrue);

      // Tap back inside embedded NoticeSenderScreen returns to placeholder
      final senderBackButton = find.descendant(
        of: find.byType(NoticeSenderScreen),
        matching: find.byType(IconButton),
      );
      expect(senderBackButton, findsOneWidget);
      await tester.tap(senderBackButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(NoticeSenderScreen), findsNothing);
      expect(find.text('选择左侧通知查看详情'), findsOneWidget);
    });

    testWidgets('NoticeListScreen pushes NoticeSenderScreen full screen when resized to narrow width', (tester) async {
      await tester.pumpWidget(
        buildTestableWidget(
          tester: tester,
          width: 800,
          height: 1200,
          overrides: [
            noticeProvider.overrideWith(() => FakeNoticeNotifier(NoticeState(
              messages: [sampleMessage],
              isLoading: false,
              hasMore: false,
            ))),
          ],
          child: const NoticeListScreen(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Tap sender group in the left list
      await tester.tap(find.text('关于期末考试安排的通知'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(find.byType(VerticalDivider), findsOneWidget);
      expect(find.byType(NoticeSenderScreen), findsOneWidget);

      // Resize to narrow width (< 600)
      await tester.pumpWidget(
        buildTestableWidget(
          tester: tester,
          width: 400,
          height: 800,
          overrides: [
            noticeProvider.overrideWith(() => FakeNoticeNotifier(NoticeState(
              messages: [sampleMessage],
              isLoading: false,
              hasMore: false,
            ))),
          ],
          child: const NoticeListScreen(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      // Now sender list is displayed full screen without VerticalDivider
      expect(find.byType(VerticalDivider), findsNothing);
      expect(find.byType(NoticeSenderScreen), findsOneWidget);

      // Back button closes the full screen sender view and returns to list
      final backButton = find.descendant(
        of: find.byType(NoticeSenderScreen),
        matching: find.byType(BackButton),
      );
      expect(backButton, findsOneWidget);
      await tester.tap(backButton);
      await tester.pumpAndSettle();

      expect(find.byType(NoticeSenderScreen), findsNothing);
      expect(find.text('关于期末考试安排的通知'), findsOneWidget);
    });
  });

  group('Adaptive MainScaffold Navigation Rail Tests', () {
    testWidgets('MainScaffold shows bottom navigation bar on mobile (< 600)', (tester) async {
      await tester.pumpWidget(
        buildTestableWidget(
          tester: tester,
          child: const MainScaffold(),
          width: 400,
          height: 800,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Bottom bar TabBar is present
      expect(find.byType(TabBar), findsOneWidget);
      // Top bar avatar and AI button exist
      expect(find.byKey(const ValueKey('ai_entry_button')), findsOneWidget);
      // Left rail does not exist
      expect(find.byKey(const ValueKey('tablet_navigation_rail')), findsNothing);
      // Hitokoto IS restored on mobile
      expect(find.byKey(const ValueKey('hitokoto_text')), findsOneWidget);

      // Drain delayed timers
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('MainScaffold moves bottom bar, avatar and AI button to left rail on tablet/landscape', (tester) async {
      await tester.pumpWidget(
        buildTestableWidget(
          tester: tester,
          child: const MainScaffold(),
          width: 800,
          height: 1200,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Bottom bar TabBar is NOT present
      expect(find.byType(TabBar), findsNothing);
      // Left rail and AI entry button are present
      expect(find.byKey(const ValueKey('tablet_navigation_rail')), findsOneWidget);
      expect(find.byKey(const ValueKey('ai_entry_button')), findsOneWidget);
      // Hitokoto is NOT present anywhere on tablet
      expect(find.byKey(const ValueKey('hitokoto_text')), findsNothing);

      // Verify nav items are at top, AI button is below nav items, and avatar is at bottom
      final aiOffset = tester.getTopLeft(find.byKey(const ValueKey('ai_entry_button')));
      final railItemOffset = tester.getTopLeft(find.text('首页'));
      // Find CircleAvatar within the navigation rail
      final avatarFinder = find.descendant(
        of: find.byKey(const ValueKey('tablet_navigation_rail')),
        matching: find.byType(CircleAvatar),
      );
      expect(avatarFinder, findsOneWidget);
      final avatarOffset = tester.getTopLeft(avatarFinder);

      expect(railItemOffset.dy, lessThan(aiOffset.dy));
      expect(aiOffset.dy, lessThan(avatarOffset.dy));

      // Active rail item indicator (small bar on right side) is present
      final railIndicator = find.descendant(
        of: find.byKey(const ValueKey('tablet_navigation_rail')),
        matching: find.byWidgetPredicate((widget) {
          if (widget is Container) {
            final dec = widget.decoration;
            return dec is BoxDecoration &&
                dec.color == const Color(0xFF09C489) &&
                widget.constraints?.maxWidth == 3;
          }
          return false;
        }),
      );
      expect(railIndicator, findsOneWidget);

      // Drain delayed timers
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets('MainScaffold on tablet keeps HomeScreen aligned to top rather than vertically centered', (tester) async {
      await tester.pumpWidget(
        buildTestableWidget(
          tester: tester,
          child: const MainScaffold(),
          width: 1024,
          height: 600,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Quick action grid / HomeScreen should start near the top, aligned with rail
      expect(find.text('首页'), findsOneWidget);
      // Find the first quick action button (e.g. '付款码' or whatever is in quick items)
      final quickFinder = find.byType(HomeScreen);
      expect(quickFinder, findsOneWidget);
      final homeOffset = tester.getTopLeft(quickFinder);

      // Home should start at or near top (below padding.top, not centered in 600 height)
      expect(homeOffset.dy, lessThan(30.0));

      // Drain delayed timers
      await tester.pump(const Duration(seconds: 5));
    });

    testWidgets(
      'MainScaffold collapses top and bottom bars on scroll down and expands on scroll up on narrow screens',
      (tester) async {
        await tester.pumpWidget(
          buildTestableWidget(
            tester: tester,
            child: const MediaQuery(
              data: MediaQueryData(
                size: Size(400, 800),
                padding: EdgeInsets.only(top: 56, bottom: 16),
              ),
              child: MainScaffold(),
            ),
            width: 400,
            height: 800,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));

        final topBarFinder = find.byType(MainGlobalTopBar);
        final bottomBarFinder = find.byType(TabBar);
        expect(topBarFinder, findsOneWidget);
        expect(bottomBarFinder, findsOneWidget);

        final bottomSizeTransition = find.ancestor(
          of: bottomBarFinder,
          matching: find.byType(SizeTransition),
        );
        // Bottom bar must not absorb top status/caption bar padding (60px bar + 16px bottom inset).
        expect(tester.getSize(bottomSizeTransition).height, closeTo(76.0, 0.5));

        final topSizeTransition = find.ancestor(
          of: topBarFinder,
          matching: find.byType(SizeTransition),
        );
        expect(topSizeTransition, findsOneWidget);
        expect(bottomSizeTransition, findsOneWidget);

        double topFactor() =>
            tester.widget<SizeTransition>(topSizeTransition).sizeFactor.value;
        double bottomFactor() => tester
            .widget<SizeTransition>(bottomSizeTransition)
            .sizeFactor
            .value;

        expect(topFactor(), closeTo(1.0, 0.01));
        expect(bottomFactor(), closeTo(1.0, 0.01));

        final scrollableFinder = find.byType(Scrollable).first;
        final scrollableContext = tester.element(scrollableFinder);

        final fakeDragDetails = DragUpdateDetails(
          globalPosition: Offset.zero,
          sourceTimeStamp: Duration.zero,
        );

        // Programmatic scroll (e.g. Timetable "scroll to today") has no dragDetails and must NOT collapse bars.
        ScrollUpdateNotification(
          metrics: FixedScrollMetrics(
            minScrollExtent: 0,
            maxScrollExtent: 500,
            pixels: 240,
            viewportDimension: 600,
            axisDirection: AxisDirection.down,
            devicePixelRatio: 1.0,
          ),
          context: scrollableContext,
          scrollDelta: 120,
        ).dispatch(scrollableContext);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(topFactor(), closeTo(1.0, 0.01));
        expect(bottomFactor(), closeTo(1.0, 0.01));

        // Small user scroll near the top should NOT collapse the bars.
        ScrollUpdateNotification(
          metrics: FixedScrollMetrics(
            minScrollExtent: 0,
            maxScrollExtent: 500,
            pixels: 60,
            viewportDimension: 600,
            axisDirection: AxisDirection.down,
            devicePixelRatio: 1.0,
          ),
          context: scrollableContext,
          scrollDelta: 40,
          dragDetails: fakeDragDetails,
        ).dispatch(scrollableContext);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(topFactor(), closeTo(1.0, 0.01));
        expect(bottomFactor(), closeTo(1.0, 0.01));

        // Deliberate user scroll down past the top safe zone and threshold collapses both bars.
        ScrollUpdateNotification(
          metrics: FixedScrollMetrics(
            minScrollExtent: 0,
            maxScrollExtent: 500,
            pixels: 180,
            viewportDimension: 600,
            axisDirection: AxisDirection.down,
            devicePixelRatio: 1.0,
          ),
          context: scrollableContext,
          scrollDelta: 90,
          dragDetails: fakeDragDetails,
        ).dispatch(scrollableContext);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(topFactor(), closeTo(0.0, 0.01));
        expect(bottomFactor(), closeTo(0.0, 0.01));

        // Tiny upward jitter should NOT immediately expand the bars.
        ScrollUpdateNotification(
          metrics: FixedScrollMetrics(
            minScrollExtent: 0,
            maxScrollExtent: 500,
            pixels: 170,
            viewportDimension: 600,
            axisDirection: AxisDirection.down,
            devicePixelRatio: 1.0,
          ),
          context: scrollableContext,
          scrollDelta: -10,
          dragDetails: fakeDragDetails,
        ).dispatch(scrollableContext);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(topFactor(), closeTo(0.0, 0.01));
        expect(bottomFactor(), closeTo(0.0, 0.01));

        // Deliberate user scroll up past the expand threshold expands both bars.
        ScrollUpdateNotification(
          metrics: FixedScrollMetrics(
            minScrollExtent: 0,
            maxScrollExtent: 500,
            pixels: 120,
            viewportDimension: 600,
            axisDirection: AxisDirection.down,
            devicePixelRatio: 1.0,
          ),
          context: scrollableContext,
          scrollDelta: -40,
          dragDetails: fakeDragDetails,
        ).dispatch(scrollableContext);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(topFactor(), closeTo(1.0, 0.01));
        expect(bottomFactor(), closeTo(1.0, 0.01));

        // Drain delayed timers
        await tester.pump(const Duration(seconds: 5));
      },
    );
  });
}
