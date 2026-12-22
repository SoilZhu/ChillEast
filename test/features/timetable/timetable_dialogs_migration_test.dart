import 'package:ChillEast/core/utils/fallback_localizations_delegate.dart';
import 'package:ChillEast/features/timetable/models/course_reminder_rule.dart';
import 'package:ChillEast/features/timetable/services/course_reminder_storage.dart';
import 'package:ChillEast/features/timetable/widgets/course_reminder_dialog.dart';
import 'package:ChillEast/features/timetable/widgets/timetable_rule_reschedule_dialog.dart';
import 'package:ChillEast/l10n/app_localizations.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeCourseReminderStorage extends CourseReminderStorage {
  @override
  Future<List<CourseReminderRule>> readRules() async => [];
}

Widget _wrapApp(Widget home, {List<Override> overrides = const []}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        AppMaterialLocalizationsDelegate(),
        AppCupertinoLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      locale: const Locale('zh'),
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
      'showTimetableRescheduleDialog resets slot, source week, and target week dropdowns when course changes',
      (tester) async {
    final courses = [
      const CourseModel(
        id: 'c1',
        name: 'Alpha Course',
        teacher: 'Prof A',
        classroom: 'A101',
        dayOfWeek: 1,
        periods: '1-2',
        startPeriod: 1,
        endPeriod: 2,
        weeks: '1-5',
      ),
      const CourseModel(
        id: 'c2',
        name: 'Alpha Course',
        teacher: 'Prof A',
        classroom: 'A102',
        dayOfWeek: 3,
        periods: '3-4',
        startPeriod: 3,
        endPeriod: 4,
        weeks: '1-5',
      ),
      const CourseModel(
        id: 'c3',
        name: 'Beta Course',
        teacher: 'Prof B',
        classroom: 'B201',
        dayOfWeek: 2,
        periods: '5-6',
        startPeriod: 5,
        endPeriod: 6,
        weeks: '8-12',
      ),
      const CourseModel(
        id: 'c4',
        name: 'Beta Course',
        teacher: 'Prof B',
        classroom: 'B202',
        dayOfWeek: 4,
        periods: '7-8',
        startPeriod: 7,
        endPeriod: 8,
        weeks: '8-12',
      ),
    ];

    await tester.pumpWidget(
      _wrapApp(
        Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showTimetableRescheduleDialog(
                context: context,
                currentCourses: courses,
                currentWeek: 2,
                onRuleApplied: () {},
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // Initially Alpha Course is selected with slot 0, source week 2, target week 2.
    expect(find.text('Alpha Course'), findsWidgets);

    // Switch slot of Alpha Course from index 0 to index 1.
    final slotDropdownFinder = find.byKey(const ValueKey('Alpha Course-0'));
    expect(slotDropdownFinder, findsOneWidget);
    await tester.tap(slotDropdownFinder);
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('3-4').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('Alpha Course-1')), findsOneWidget);

    // Change course to Beta Course (weeks 8-12, currentWeek 2 is not in 8-12,
    // so source week and target week must reset to 8 and slot index to 0).
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beta Course').last);
    await tester.pumpAndSettle();

    // Verify slot reset to 0 for Beta Course, source week reset to 8, target week reset to 8.
    expect(find.byKey(const ValueKey('Beta Course-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('Beta Course-0-8')), findsOneWidget);
    expect(find.byKey(const ValueKey(8)), findsOneWidget);

    // Also verify displayed text reflects week 8 (target & source) and Beta Course slot 0 (5-6).
    expect(find.textContaining('5-6'), findsWidgets);
    expect(find.textContaining('第8周'), findsWidgets);
  });

  testWidgets(
      'CourseReminderDialog updates selected scope via both row tap and Radio tap',
      (tester) async {
    const course = CourseModel(
      id: 'c_math',
      name: '高等数学',
      teacher: '张老师',
      classroom: '教一101',
      dayOfWeek: 1,
      periods: '1-2',
      startPeriod: 1,
      endPeriod: 2,
      weeks: '1-16',
    );

    await tester.pumpWidget(
      _wrapApp(
        const Scaffold(
          body: CourseReminderDialog(
            course: course,
            weekNumber: 3,
          ),
        ),
        overrides: [
          courseReminderStorageProvider
              .overrideWithValue(_FakeCourseReminderStorage()),
        ],
      ),
    );
    await tester.pumpAndSettle();

    RadioGroup<ReminderScope> getGroup() =>
        tester.widget<RadioGroup<ReminderScope>>(
          find.byType(RadioGroup<ReminderScope>),
        );

    expect(getGroup().groupValue, ReminderScope.onlyThis);

    // Tap the Radio widget for ReminderScope.thisWeek directly.
    final thisWeekRadio = find.byWidgetPredicate(
      (w) => w is Radio<ReminderScope> && w.value == ReminderScope.thisWeek,
    );
    await tester.ensureVisible(thisWeekRadio);
    await tester.tap(thisWeekRadio);
    await tester.pumpAndSettle();
    expect(getGroup().groupValue, ReminderScope.thisWeek);

    // Tap the row text (InkWell) for ReminderScope.all.
    final allScopeSubtitle = find.text('全学期该课程的所有课时');
    await tester.ensureVisible(allScopeSubtitle);
    await tester.tap(allScopeSubtitle);
    await tester.pumpAndSettle();
    expect(getGroup().groupValue, ReminderScope.all);
  });
}
