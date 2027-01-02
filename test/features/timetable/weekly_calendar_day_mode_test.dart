import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:ChillEast/features/timetable/utils/course_color_utils.dart';
import 'package:ChillEast/features/timetable/widgets/timetable_sub_header.dart';
import 'package:ChillEast/features/timetable/widgets/weekly_calendar_header_and_axis.dart';
import 'package:ChillEast/features/timetable/widgets/weekly_calendar_view.dart';
import 'package:ChillEast/l10n/app_localizations.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CourseColorUtils.resetForTesting();
  });

  group('ThreeDayScrollPhysics', () {
    const double dayWidth = 100.0;
    const physics = ThreeDayScrollPhysics(dayWidth: dayWidth);

    ScrollMetrics metricsAt(double pixels, {double maxExtent = 13700.0}) {
      return FixedScrollMetrics(
        minScrollExtent: 0.0,
        maxScrollExtent: maxExtent,
        pixels: pixels,
        viewportDimension: dayWidth * 3,
        axisDirection: AxisDirection.right,
        devicePixelRatio: 1.0,
      );
    }

    test('slow swipe snaps 1 day at a time', () {
      expect(physics.computeTargetPixels(metricsAt(460), 80), 500.0);
      expect(physics.computeTargetPixels(metricsAt(440), -80), 400.0);
      expect(physics.computeTargetPixels(metricsAt(555), 0), 600.0);
    });

    test('normal velocity flick steps 3 days from current window', () {
      // Starting at day 4, normal flick forward jumps to day 7.
      expect(physics.computeTargetPixels(metricsAt(420), 700), 700.0);
      // After a 1-day slow shift to day 5, normal flick forward jumps to day 8.
      expect(physics.computeTargetPixels(metricsAt(520), 700), 800.0);
      // Normal flick backward from near day 5 jumps to day 2.
      expect(physics.computeTargetPixels(metricsAt(480), -700), 200.0);
    });

    test('clamps within valid day bounds', () {
      expect(physics.computeTargetPixels(metricsAt(100), -700), 0.0);
      expect(physics.computeTargetPixels(metricsAt(13600), 700), 13700.0);
    });
  });

  testWidgets(
      'TimetableSubHeader shows day-view toggle only on Week tab to the left of tune icon',
      (tester) async {
    bool isThreeDay = false;
    int toggleCalls = 0;

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('zh'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: StatefulBuilder(
          builder: (context, setState) {
            return DefaultTabController(
              length: 2,
              child: Builder(
                builder: (context) {
                  final controller = DefaultTabController.of(context);
                  return Scaffold(
                    body: TimetableSubHeader(
                      tabController: controller,
                      hasLocalTimetable: true,
                      isLoading: false,
                      isThreeDayView: isThreeDay,
                      onToggleDayView: () {
                        toggleCalls++;
                        setState(() {
                          isThreeDay = !isThreeDay;
                        });
                      },
                      onModifyRules: () {},
                      onToday: () {},
                      onManualRefresh: () {},
                      onShare: () {},
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Agenda tab (index 0): toggle button is hidden.
    expect(find.byIcon(Icons.calendar_view_week_outlined), findsNothing);
    expect(find.byIcon(Icons.view_week_outlined), findsNothing);

    // Switch to Week tab (index 1).
    await tester.tap(find.text('周'));
    await tester.pumpAndSettle();

    // 7-day icon is visible and positioned to the left of today icon.
    final sevenDayFinder = find.byIcon(Icons.calendar_view_week_outlined);
    final todayFinder = find.byIcon(Icons.today_rounded);
    expect(sevenDayFinder, findsOneWidget);
    expect(todayFinder, findsOneWidget);
    expect(
      tester.getCenter(sevenDayFinder).dx,
      lessThan(tester.getCenter(todayFinder).dx),
    );

    // Tap to switch to 3-day view.
    await tester.tap(sevenDayFinder);
    await tester.pumpAndSettle();
    expect(toggleCalls, 1);
    expect(find.byIcon(Icons.view_week_outlined), findsOneWidget);
    expect(find.byIcon(Icons.calendar_view_week_outlined), findsNothing);

    // Tap again to switch back to 7-day view.
    await tester.tap(find.byIcon(Icons.view_week_outlined));
    await tester.pumpAndSettle();
    expect(toggleCalls, 2);
    expect(find.byIcon(Icons.calendar_view_week_outlined), findsOneWidget);
    expect(find.byIcon(Icons.view_week_outlined), findsNothing);
  });

  testWidgets(
      'WeeklyCalendarView keeps time axis pinned and smoothly animates column width between 7 and 3 days',
      (tester) async {
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    const courses = [
      CourseModel(
        id: 'c1',
        name: '高等数学',
        teacher: '张老师',
        classroom: '理科楼101',
        weeks: '1-20',
        periods: '01-02',
        dayOfWeek: 1,
        startPeriod: 1,
        endPeriod: 2,
      ),
    ];

    Widget buildView(bool isThreeDay) {
      return ProviderScope(
        child: MaterialApp(
          locale: const Locale('zh'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: WeeklyCalendarView(
              courses: courses,
              firstWeekMonday: monday,
              isThreeDayView: isThreeDay,
            ),
          ),
        ),
      );
    }

    // 7-day mode
    await tester.pumpWidget(buildView(false));
    await tester.pumpAndSettle();

    final stripFinder = find.byKey(const ValueKey('calendar_day_strip'));
    expect(stripFinder, findsOneWidget);
    expect(
      find.descendant(
        of: stripFinder,
        matching: find.byType(WeeklyCalendarTimeAxis),
      ),
      findsNothing,
    );
    expect(find.byType(WeeklyCalendarTimeAxis), findsOneWidget);

    final width7 = tester.widget<ListView>(stripFinder).itemExtent!;
    final axisRect7Before =
        tester.getRect(find.byType(WeeklyCalendarTimeAxis));
    await tester.drag(stripFinder, const Offset(-150, 0));
    await tester.pump();
    final axisRect7After =
        tester.getRect(find.byType(WeeklyCalendarTimeAxis));
    expect(axisRect7After.left, equals(axisRect7Before.left));
    await tester.pumpAndSettle();

    // Switch to 3-day mode and sample mid-animation width from rendered day header cell.
    await tester.pumpWidget(buildView(true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final widthMid =
        tester.getSize(find.byType(WeeklyCalendarDayHeaderCell).first).width;
    expect(widthMid, greaterThan(width7));

    await tester.pumpAndSettle();
    final width3 = tester.widget<ListView>(stripFinder).itemExtent!;
    expect(width3, greaterThan(widthMid));
    expect(width3 / width7, closeTo(7 / 3, 0.05));

    // Time axis still pinned during drag in 3-day mode.
    final axisRect3Before =
        tester.getRect(find.byType(WeeklyCalendarTimeAxis));
    await tester.drag(stripFinder, const Offset(-120, 0));
    await tester.pump();
    final axisRect3After =
        tester.getRect(find.byType(WeeklyCalendarTimeAxis));
    expect(axisRect3After.left, equals(axisRect3Before.left));
    await tester.pumpAndSettle();

    // jumpToToday works after toggling and dragging in 3-day mode.
    final state = tester.state<WeeklyCalendarViewState>(
      find.byType(WeeklyCalendarView),
    );
    final listViewBefore3 = tester.widget<ListView>(stripFinder);
    final offsetBeforeJump3 = listViewBefore3.controller!.offset;
    expect(offsetBeforeJump3, greaterThan(0));
    state.jumpToToday();
    await tester.pumpAndSettle();
    final todayOffset3 =
        (now.difference(monday).inDays) * width3;
    expect(
      listViewBefore3.controller!.offset,
      closeTo(todayOffset3, 2.0),
    );

    // Toggle back to 7-day mode, drag away, then jumpToToday.
    await tester.pumpWidget(buildView(false));
    await tester.pumpAndSettle();
    await tester.drag(stripFinder, const Offset(-600, 0));
    await tester.pumpAndSettle();
    final listViewBefore7 = tester.widget<ListView>(stripFinder);
    expect(listViewBefore7.controller!.offset, greaterThan(0));
    state.jumpToToday();
    await tester.pumpAndSettle();
    expect(listViewBefore7.controller!.offset, closeTo(0.0, 2.0));
  });
}
