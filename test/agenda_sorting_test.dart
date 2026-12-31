import 'package:ChillEast/core/state/auth_state.dart';
import 'package:ChillEast/core/theme/app_tokens.dart';
import 'package:ChillEast/features/home/models/home_feed_models.dart';
import 'package:ChillEast/features/home/providers/home_hooks.dart';
import 'package:ChillEast/features/home/widgets/home_timetable_preview_section.dart';
import 'package:ChillEast/features/timetable/models/timetable_agenda_item.dart';
import 'package:ChillEast/features/timetable/widgets/timetable_agenda_view.dart';
import 'package:ChillEast/l10n/app_localizations.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(status: AuthStatus.authenticated);
}

Widget _wrapWithApp(Widget child, {List<Override> overrides = const []}) {
  return ProviderScope(
    overrides: overrides,
    child: MaterialApp(
      theme: ThemeData.light().copyWith(
        extensions: const [AppSemanticColors.light],
      ),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('zh'),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets('HomeTimetablePreviewSection mixes exams and courses by time',
      (tester) async {
    final day = DateTime(2026, 12, 30);
    final courses = [
      const HomeCourseItem(
        name: '早课',
        classroom: 'A101',
        teacher: '师1',
        weeks: '1-16',
        dayOfWeek: 3,
        startPeriod: 1,
        endPeriod: 2,
        startTimeText: '08:00',
        endTimeText: '09:40',
        color: Colors.blue,
      ),
      const HomeCourseItem(
        name: '异常课',
        classroom: 'Z999',
        teacher: '师X',
        weeks: '1-16',
        dayOfWeek: 3,
        startPeriod: 99,
        endPeriod: 99,
        startTimeText: '00:00',
        endTimeText: '00:00',
        color: Colors.grey,
      ),
    ];
    final exams = [
      HomeExamItem(
        title: '高数期末',
        courseName: '',
        time: DateTime(2026, 12, 30, 8, 0),
        location: 'B202',
        status: '',
        detailUrl: '',
        isCurrentSemester: true,
        isExpired: false,
      ),
      HomeExamItem(
        title: '英语听力',
        courseName: '',
        time: DateTime(2026, 12, 30, 14, 0),
        location: 'C303',
        status: '',
        detailUrl: '',
        isCurrentSemester: true,
        isExpired: false,
      ),
    ];

    await tester.pumpWidget(
      _wrapWithApp(
        HomeTimetablePreviewSection(
          isLoading: false,
          isShowingTomorrow: false,
          previewDate: day,
          courses: courses,
          onMoreTap: () {},
        ),
        overrides: [
          authStateProvider.overrideWith(_TestAuthNotifier.new),
          homeExamsProvider.overrideWith((ref) => AsyncData(exams)),
        ],
      ),
    );
    await tester.pump();

    // 08:00 高数期末 (exam) -> 08:00 早课 (course) -> 14:00 英语听力 (exam) -> 异常课
    final ys = [
      tester.getTopLeft(find.text('高数期末')).dy,
      tester.getTopLeft(find.text('早课')).dy,
      tester.getTopLeft(find.text('英语听力')).dy,
      tester.getTopLeft(find.text('异常课')).dy,
    ];
    expect(ys[0] < ys[1], isTrue);
    expect(ys[1] < ys[2], isTrue);
    expect(ys[2] < ys[3], isTrue);
  });

  testWidgets(
      'TimetableAgendaView mixes exams, homework, and courses by time with tie-break exam > homework > course',
      (tester) async {
    final day = DateTime(2026, 12, 30);
    final courses = [
      CourseModel(
        id: 'c1',
        name: '早课',
        teacher: '师1',
        classroom: 'A101',
        weeks: '1-16',
        periods: '01-02',
        dayOfWeek: 3,
        startPeriod: 1,
        endPeriod: 2,
      ),
      CourseModel(
        id: 'c2',
        name: '午课',
        teacher: '师2',
        classroom: 'A102',
        weeks: '1-16',
        periods: '05-06',
        dayOfWeek: 3,
        startPeriod: 5,
        endPeriod: 6,
      ),
      CourseModel(
        id: 'c99',
        name: '异常课',
        teacher: '师X',
        classroom: 'Z999',
        weeks: '1-16',
        periods: '99-99',
        dayOfWeek: 3,
        startPeriod: 99,
        endPeriod: 99,
      ),
    ];
    final externalItems = [
      TimetableAgendaItem(
        kind: TimetableAgendaItemKind.exam,
        id: 'e1',
        title: '早8考试',
        courseName: '',
        time: DateTime(2026, 12, 30, 8, 0),
        location: 'B202',
      ),
      TimetableAgendaItem(
        kind: TimetableAgendaItemKind.homework,
        id: 'h1',
        title: '早8作业',
        courseName: '',
        time: DateTime(2026, 12, 30, 8, 0),
      ),
      TimetableAgendaItem(
        kind: TimetableAgendaItemKind.homework,
        id: 'h2',
        title: '晚8作业',
        courseName: '',
        time: DateTime(2026, 12, 30, 20, 0),
      ),
      TimetableAgendaItem(
        kind: TimetableAgendaItemKind.exam,
        id: 'e2',
        title: '晚6考试',
        courseName: '',
        time: DateTime(2026, 12, 30, 18, 0),
      ),
    ];

    final controller = ScrollController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      _wrapWithApp(
        TimetableAgendaView(
          agendaTimeline: [MapEntry(day, courses)],
          scrollController: controller,
          firstWeekMonday: DateTime(2026, 9, 7),
        ),
        overrides: [
          timetableExternalAgendaItemsProvider.overrideWithValue(externalItems),
        ],
      ),
    );
    await tester.pump();

    // 08:00 同刻: 早8考试 > 早8作业 > 早课
    // 14:30: 午课
    // 18:00: 晚6考试
    // 20:00: 晚8作业
    // 异常节次: 异常课
    final ys = [
      tester.getTopLeft(find.text('早8考试')).dy,
      tester.getTopLeft(find.text('早8作业')).dy,
      tester.getTopLeft(find.text('早课')).dy,
      tester.getTopLeft(find.text('午课')).dy,
      tester.getTopLeft(find.text('晚6考试')).dy,
      tester.getTopLeft(find.text('晚8作业')).dy,
      tester.getTopLeft(find.text('异常课')).dy,
    ];
    for (int i = 0; i < ys.length - 1; i++) {
      expect(ys[i] < ys[i + 1], isTrue, reason: 'index $i out of order: $ys');
    }
  });
}
