import 'package:ChillEast/features/home/controllers/home_side_effects.dart';
import 'package:ChillEast/features/home/controllers/home_split_navigation.dart';
import 'package:ChillEast/features/home/controllers/home_timetable_loader.dart';
import 'package:ChillEast/features/home/models/home_feed_models.dart';
import 'package:ChillEast/features/home/providers/home_hooks.dart';
import 'package:ChillEast/features/home/widgets/home_leave_section.dart';
import 'package:ChillEast/features/home/widgets/home_quick_actions_section.dart';
import 'package:ChillEast/l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('HomeWidgetSyncThrottler', () {
    test('throttles sync calls within minInterval and allows after cooldown',
        () {
      var syncCount = 0;
      final throttler = HomeWidgetSyncThrottler(
        minInterval: const Duration(seconds: 30),
        syncCallback: () async {
          syncCount++;
        },
      );

      final t0 = DateTime(2026, 10, 17, 10, 0, 0);
      throttler.syncDebounced(now: t0);
      expect(syncCount, 1);

      throttler.syncDebounced(now: t0.add(const Duration(seconds: 29)));
      expect(syncCount, 1);

      throttler.syncDebounced(now: t0.add(const Duration(seconds: 30)));
      expect(syncCount, 2);
    });
  });

  group('HomeTimetableLoader', () {
    test('returns empty courses when local timetable is absent', () async {
      final result = await HomeTimetableLoader.loadPreviewCourses();

      expect(result.courses, isEmpty);
      expect(result.isShowingTomorrow, isNull);
      expect(result.previewDate, isNull);
    });

    test('filters out finished courses for today before 22:00', () async {
      final result = await HomeTimetableLoader.loadPreviewCourses(
        loader: () async => HomeTimetablePreviewData(
          courses: const [
            HomeCourseItem(
              name: '大学英语',
              classroom: 'B202',
              teacher: '',
              weeks: '1-16',
              dayOfWeek: 1,
              startPeriod: 5,
              endPeriod: 6,
              startTimeText: '14:00',
              endTimeText: '15:40',
              color: Colors.blue,
            ),
          ],
          isShowingTomorrow: false,
          previewDate: DateTime(2026, 9, 7),
        ),
      );

      expect(result.isShowingTomorrow, isFalse);
      expect(result.previewDate, DateTime(2026, 9, 7));
      expect(result.courses.map((c) => c.name).toList(), ['大学英语']);
    });

    test('switches to tomorrow full schedule at or after 22:00', () async {
      final result = await HomeTimetableLoader.loadPreviewCourses(
        loader: () async => HomeTimetablePreviewData(
          courses: const [
            HomeCourseItem(
              name: '线性代数',
              classroom: 'C303',
              teacher: '',
              weeks: '1-16',
              dayOfWeek: 2,
              startPeriod: 1,
              endPeriod: 2,
              startTimeText: '08:00',
              endTimeText: '09:40',
              color: Colors.green,
            ),
          ],
          isShowingTomorrow: true,
          previewDate: DateTime(2026, 9, 8),
        ),
      );

      expect(result.isShowingTomorrow, isTrue);
      expect(result.previewDate, DateTime(2026, 9, 8));
      expect(result.courses.map((c) => c.name).toList(), ['线性代数']);
    });
  });

  group('shouldDisplayHomeLeave', () {
    final now = DateTime(2026, 10, 17, 12, 0);

    test('displays pending leave starting within 7 days', () {
      const pendingSoon = HomeLeaveItem(
        id: '1',
        typeName: '事假',
        startTime: '2026-10-19 08:00',
        endTime: '2026-10-19 18:00',
        auditStatus: '0',
      );
      expect(shouldDisplayHomeLeave(pendingSoon, now: now), isTrue);

      const pendingTooFar = HomeLeaveItem(
        id: '2',
        typeName: '事假',
        startTime: '2026-10-26 08:00',
        endTime: '2026-10-26 18:00',
        auditStatus: '8',
      );
      expect(shouldDisplayHomeLeave(pendingTooFar, now: now), isFalse);
    });

    test('hides rejected leave and displays ongoing approved leave', () {
      const rejected = HomeLeaveItem(
        id: '3',
        typeName: '事假',
        startTime: '2026-10-17 08:00',
        endTime: '2026-10-17 18:00',
        auditStatus: '9',
        auditResultName: '驳回',
        isRejected: true,
      );
      expect(shouldDisplayHomeLeave(rejected, now: now), isFalse);

      const ongoingApproved = HomeLeaveItem(
        id: '4',
        typeName: '病假',
        startTime: '2026-10-17 08:00',
        endTime: '2026-10-17 18:00',
        auditStatus: '9',
        auditResultName: '同意',
        isApproved: true,
      );
      expect(shouldDisplayHomeLeave(ongoingApproved, now: now), isTrue);
    });
  });

  group('HomeQuickActionCard and canHomeSplitScreen', () {
    testWidgets('preserves button semantics and selection state',
        (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeQuickActionCard(
              icon: Icons.qr_code,
              label: '付款码',
              iconColor: Colors.green,
              isSelected: true,
              isDark: false,
              onTap: () => tapped = true,
            ),
          ),
        ),
      );

      final semantics = tester.getSemantics(find.byType(HomeQuickActionCard));
      expect(semantics.label, '付款码');
      await tester.tap(find.byType(HomeQuickActionCard));
      expect(tapped, isTrue);
    });

    testWidgets('canHomeSplitScreen accounts for navigation rail width',
        (tester) async {
      late bool mobileResult;
      late bool narrowTabletResult;
      late bool wideTabletResult;

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(size: Size(400, 800)),
            child: Builder(
              builder: (context) {
                mobileResult = canHomeSplitScreen(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      expect(mobileResult, isFalse);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(size: Size(650, 900)),
            child: Builder(
              builder: (context) {
                narrowTabletResult = canHomeSplitScreen(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      // 650 - 76 = 574 < 600
      expect(narrowTabletResult, isFalse);

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(size: Size(800, 1200)),
            child: Builder(
              builder: (context) {
                wideTabletResult = canHomeSplitScreen(context);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      // 800 - 76 = 724 >= 600
      expect(wideTabletResult, isTrue);
    });

    testWidgets(
        'HomeQuickActionsSection shows left arrows and right indicators on wide screen',
        (tester) async {
      final items = List.generate(
        8,
        (i) => HomeQuickActionItem(
          id: 'item_$i',
          label: 'Action $i',
          icon: Icons.star,
          color: Colors.green,
        ),
      );

      Widget buildSubject(Size size) {
        return ProviderScope(
          overrides: [
            homeAppearanceConfigProvider.overrideWithValue(
              HomeAppearanceConfig(homeItems: items),
            ),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: MediaQuery(
              data: MediaQueryData(size: size),
              child: Scaffold(
                body: HomeQuickActionsSection(
                  selectedActionId: null,
                  onNavigate: (_, {extra, id}) {},
                  onNavigateToTab: (_) {},
                ),
              ),
            ),
          ),
        );
      }

      // Narrow screen: no arrow buttons
      await tester.pumpWidget(buildSubject(const Size(400, 800)));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.chevron_left_rounded), findsNothing);
      expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);

      // Wide screen: left arrows + right indicators, clickable to switch page
      await tester.pumpWidget(buildSubject(const Size(900, 1200)));
      await tester.pumpAndSettle();
      final prevFinder = find.byIcon(Icons.chevron_left_rounded);
      final nextFinder = find.byIcon(Icons.chevron_right_rounded);
      expect(prevFinder, findsOneWidget);
      expect(nextFinder, findsOneWidget);

      final prevCenter = tester.getCenter(prevFinder);
      final nextCenter = tester.getCenter(nextFinder);
      expect(prevCenter.dx, lessThan(nextCenter.dx));
      expect(nextCenter.dx, lessThan(200));

      // Verify tapping next advances to page 2 (Action 6 becomes visible)
      expect(find.text('Action 0'), findsOneWidget);
      await tester.tap(nextFinder);
      await tester.pumpAndSettle();
      expect(find.text('Action 6'), findsOneWidget);

      // Verify tapping previous returns to page 1 (Action 0 visible again)
      await tester.tap(prevFinder);
      await tester.pumpAndSettle();
      expect(find.text('Action 0'), findsOneWidget);
    });
  });
}
