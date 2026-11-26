import 'package:ChillEast/features/home/controllers/home_side_effects.dart';
import 'package:ChillEast/features/home/controllers/home_split_navigation.dart';
import 'package:ChillEast/features/home/controllers/home_timetable_loader.dart';
import 'package:ChillEast/features/home/widgets/home_leave_section.dart';
import 'package:ChillEast/features/home/widgets/home_quick_actions_section.dart';
import 'package:ChillEast/features/leave/models/leave_models.dart';
import 'package:ChillEast/features/timetable/services/timetable_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeTimetableStorage extends TimetableStorage {
  final bool hasTimetable;
  final String? icsContent;
  final DateTime firstWeekMonday;

  _FakeTimetableStorage({
    required this.hasTimetable,
    this.icsContent,
    DateTime? firstWeekMonday,
  }) : firstWeekMonday = firstWeekMonday ?? DateTime(2026, 9, 7);

  @override
  Future<bool> hasLocalTimetable() async => hasTimetable;

  @override
  Future<String?> readTimetable() async => icsContent;

  @override
  Future<DateTime> resolveFirstWeekMonday() async => firstWeekMonday;
}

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
    const sampleIcs = '''
BEGIN:VCALENDAR
BEGIN:VEVENT
SUMMARY:高等数学
LOCATION:A101
DESCRIPTION:第1-16周
DTSTART:20260907T080000
DTEND:20260907T094000
END:VEVENT
BEGIN:VEVENT
SUMMARY:大学英语
LOCATION:B202
DESCRIPTION:第1-16周
DTSTART:20260907T140000
DTEND:20260907T154000
END:VEVENT
BEGIN:VEVENT
SUMMARY:线性代数
LOCATION:C303
DESCRIPTION:第1-16周
DTSTART:20260908T080000
DTEND:20260908T094000
END:VEVENT
END:VCALENDAR
''';

    test('returns empty courses when local timetable is absent', () async {
      final result = await HomeTimetableLoader.loadPreviewCourses(
        storage: _FakeTimetableStorage(hasTimetable: false),
      );

      expect(result.courses, isEmpty);
      expect(result.isShowingTomorrow, isNull);
      expect(result.previewDate, isNull);
    });

    test('filters out finished courses for today before 22:00', () async {
      // Monday week 1 at 10:30: 高等数学 (08:00-09:40) ended; 大学英语 (14:00-15:40) upcoming.
      final result = await HomeTimetableLoader.loadPreviewCourses(
        storage: _FakeTimetableStorage(
          hasTimetable: true,
          icsContent: sampleIcs,
          firstWeekMonday: DateTime(2026, 9, 7),
        ),
        now: DateTime(2026, 9, 7, 10, 30),
      );

      expect(result.isShowingTomorrow, isFalse);
      expect(result.previewDate, DateTime(2026, 9, 7));
      expect(result.courses.map((c) => c.name).toList(), ['大学英语']);
    });

    test('switches to tomorrow full schedule at or after 22:00', () async {
      final result = await HomeTimetableLoader.loadPreviewCourses(
        storage: _FakeTimetableStorage(
          hasTimetable: true,
          icsContent: sampleIcs,
          firstWeekMonday: DateTime(2026, 9, 7),
        ),
        now: DateTime(2026, 9, 7, 22, 0),
      );

      expect(result.isShowingTomorrow, isTrue);
      expect(result.previewDate, DateTime(2026, 9, 8));
      expect(result.courses.map((c) => c.name).toList(), ['线性代数']);
    });
  });

  group('shouldDisplayHomeLeave', () {
    final now = DateTime(2026, 10, 17, 12, 0);

    test('displays pending leave starting within 7 days', () {
      const pendingSoon = LeaveRecord(
        id: '1',
        typeName: '事假',
        startTime: '2026-10-19 08:00',
        endTime: '2026-10-19 18:00',
        auditStatus: '0',
      );
      expect(shouldDisplayHomeLeave(pendingSoon, now: now), isTrue);

      const pendingTooFar = LeaveRecord(
        id: '2',
        typeName: '事假',
        startTime: '2026-10-26 08:00',
        endTime: '2026-10-26 18:00',
        auditStatus: '8',
      );
      expect(shouldDisplayHomeLeave(pendingTooFar, now: now), isFalse);
    });

    test('hides rejected leave and displays ongoing approved leave', () {
      const rejected = LeaveRecord(
        id: '3',
        typeName: '事假',
        startTime: '2026-10-17 08:00',
        endTime: '2026-10-17 18:00',
        auditStatus: '9',
        auditResultName: '驳回',
      );
      expect(shouldDisplayHomeLeave(rejected, now: now), isFalse);

      const ongoingApproved = LeaveRecord(
        id: '4',
        typeName: '病假',
        startTime: '2026-10-17 08:00',
        endTime: '2026-10-17 18:00',
        auditStatus: '9',
        auditResultName: '同意',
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
  });
}
