import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/auth_state.dart';
import '../../core/theme/app_tokens.dart';
import '../../features/home/models/home_feed_models.dart';
import '../../features/home/providers/home_hooks.dart';
import '../../features/score/providers/score_provider.dart';
import '../../features/timetable/providers/timetable_status_provider.dart';

/// Compile-time switch enabled via `--dart-define=CHILLEAST_MOCK=true`.
const bool kChilleastMockMode = bool.fromEnvironment('CHILLEAST_MOCK');

class _MockAuthNotifier extends AuthNotifier {
  @override
  AuthState build() {
    return const AuthState(
      status: AuthStatus.authenticated,
      username: '2020000001',
      realName: 'Mock Student',
      uid: 'mock-uid',
      isInitialized: true,
    );
  }
}

class _MockScoreNotifier extends ScoreNotifier {
  @override
  ScoreState build() {
    final semester = SemesterModel(
      id: '2025-2026-2',
      name: '2025-2026-2',
      isActive: true,
    );
    return ScoreState(
      isLoading: false,
      semesters: [semester],
      selectedSemester: semester,
      scores: [
        ScoreModel(
          courseName: 'Data Structures',
          score: '92',
          credit: '4.0',
          examType: 'Normal',
          courseNature: 'Required',
          courseCode: 'CS201',
        ),
        ScoreModel(
          courseName: 'Computer Networks',
          score: '88',
          credit: '3.5',
          examType: 'Normal',
          courseNature: 'Required',
          courseCode: 'CS302',
        ),
        ScoreModel(
          courseName: 'Software Engineering',
          score: '95',
          credit: '3.0',
          examType: 'Normal',
          courseNature: 'Elective',
          courseCode: 'CS305',
        ),
      ],
    );
  }
}

class _MockTimetableStatusNotifier extends TimetableStatusNotifier {
  @override
  bool build() => false;

  @override
  Future<void> checkStatus({bool forceNotify = false}) async {
    state = false;
  }
}

/// Provider overrides used when running under `CHILLEAST_MOCK=true`.
List<Override> buildMockProviderOverrides() {
  return [
    authStateProvider.overrideWith(_MockAuthNotifier.new),
    homeBalanceProvider.overrideWithValue(
      const HomeBalanceData(
        cardName: 'Mock Student',
        cardIdSerial: '2020000001',
        cardBalanceText: '128.50',
        electricityBalance: 46.20,
        hasCardInfo: true,
      ),
    ),
    homeTimetablePreviewLoaderProvider.overrideWithValue(
      () async => HomeTimetablePreviewData(
        courses: [
          HomeCourseItem(
            name: 'Data Structures',
            classroom: '10教-302',
            teacher: 'Prof. Zhang',
            weeks: '1-16',
            dayOfWeek: 4,
            startPeriod: 1,
            endPeriod: 2,
            startTimeText: '08:00',
            endTimeText: '09:40',
            color: AppSemanticColors.light.brandPrimary,
          ),
        ],
        isShowingTomorrow: false,
        previewDate: DateTime(2026, 10, 15),
      ),
    ),
    homeExamsProvider.overrideWithValue(const AsyncValue.data([])),
    homeHomeworksProvider.overrideWithValue(const AsyncValue.data([])),
    homeLeavesProvider.overrideWithValue(const AsyncValue.data([])),
    homeLibraryReservesProvider.overrideWithValue(const AsyncValue.data([])),
    scoreProvider.overrideWith(_MockScoreNotifier.new),
    timetableStatusProvider.overrideWith(_MockTimetableStatusNotifier.new),
  ];
}
