import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/auth_state.dart';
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
  final now = DateTime.now();
  String fmtDateTime(DateTime d) {
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    final h = d.hour.toString().padLeft(2, '0');
    final min = d.minute.toString().padLeft(2, '0');
    return '${d.year}-$m-$day $h:$min';
  }

  final leaveStart = now.subtract(const Duration(hours: 2));
  final leaveEnd = now.add(const Duration(hours: 6));

  return [
    authStateProvider.overrideWith(_MockAuthNotifier.new),
    homeSemesterStatusProvider.overrideWith(
      (ref) async => (currentWeek: 15, semesterKey: '2026-09-07'),
    ),
    homeBalanceProvider.overrideWithValue(
      const HomeBalanceData(
        cardName: 'Mock Student',
        cardIdSerial: '2020000001',
        cardBalanceText: '128.50',
        electricityBalance: 6.80,
        electricitySlots: [
          HomeElectricitySlot(
            slot: 0,
            areaName: '丰泽学生公寓',
            buildingName: '丰泽 5 栋',
            roomName: '312',
            roomId: '5-312',
            rawBalance: '46.20',
          ),
          HomeElectricitySlot(
            slot: 1,
            areaName: '东湖实验室',
            buildingName: '11 教 B 区',
            roomName: '204',
            roomId: '11B-204',
            rawBalance: '6.80',
          ),
        ],
        hasCardInfo: true,
      ),
    ),
    homeTimetablePreviewLoaderProvider.overrideWithValue(
      () async => HomeTimetablePreviewData(
        courses: [
          HomeCourseItem(
            name: '数据结构与算法',
            classroom: '10教-302',
            teacher: '张老师',
            weeks: '1-16',
            dayOfWeek: now.weekday,
            startPeriod: 1,
            endPeriod: 2,
            startTimeText: '08:00',
            endTimeText: '09:40',
            color: const Color(0xFF303F9F),
          ),
          HomeCourseItem(
            name: '自动控制原理',
            classroom: '11教-204',
            teacher: '李老师',
            weeks: '1-16',
            dayOfWeek: now.weekday,
            startPeriod: 3,
            endPeriod: 4,
            startTimeText: '10:00',
            endTimeText: '11:40',
            color: const Color(0xFFE64A19),
          ),
        ],
        isShowingTomorrow: false,
        previewDate: now,
      ),
    ),
    homeExamsProvider.overrideWithValue(
      AsyncValue.data([
        HomeExamItem(
          title: '期末考试',
          courseName: '计算机网络',
          time: now.add(const Duration(days: 2, hours: 3)),
          location: '十一教南 101',
          isCurrentSemester: true,
        ),
      ]),
    ),
    homeLibraryReservesProvider.overrideWithValue(
      AsyncValue.data([
        HomeLibraryReserveItem(
          id: 1001,
          seatNum: 'A042',
          fullRoomName: '新图书馆三楼 · 东区自习室',
          thirdLevelName: '三楼东区',
          today: '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
          startTime: now.subtract(const Duration(minutes: 5)),
          endTime: now.add(const Duration(hours: 3)),
        ),
      ]),
    ),
    homeHomeworksProvider.overrideWithValue(
      AsyncValue.data([
        HomeHomeworkItem(
          id: 'hw-1',
          title: '课程实验六',
          courseName: '自动控制原理',
          endTime: now.add(const Duration(hours: 18)),
          isPending: true,
        ),
        HomeHomeworkItem(
          id: 'hw-2',
          title: '课程实验五',
          courseName: '自动控制原理',
          endTime: now.add(const Duration(days: 3)),
          isPending: true,
        ),
        const HomeHomeworkItem(
          id: 'hw-3',
          title: '课程实验四',
          courseName: '自动控制原理',
          isPending: true,
        ),
      ]),
    ),
    homeLeavesProvider.overrideWithValue(
      AsyncValue.data([
        HomeLeaveItem(
          id: 'leave-1',
          typeName: '事假',
          timeRange: '${fmtDateTime(leaveStart)} 至 ${fmtDateTime(leaveEnd)}',
          startTime: fmtDateTime(leaveStart),
          endTime: fmtDateTime(leaveEnd),
          auditStatus: '9',
          auditStatusName: '审核通过',
          auditResultName: '同意',
          isApproved: true,
        ),
      ]),
    ),
    homeRepairsProvider.overrideWithValue(
      AsyncValue.data([
        HomeRepairItem(
          id: 'repair-1',
          title: '丰泽公寓 5 栋 312 阳台灯损坏',
          statusName: '处理中',
          address: '丰泽 5 栋 312',
          createdAt: now.subtract(const Duration(days: 1)),
        ),
        HomeRepairItem(
          id: 'repair-2',
          title: '卫生间水龙头漏水',
          statusName: '待派单',
          address: '丰泽 5 栋 312',
          createdAt: now.subtract(const Duration(days: 2)),
        ),
      ]),
    ),
    homeEhallOrdersProvider.overrideWithValue(
      AsyncValue.data([
        HomeEhallOrderItem(
          id: 'ehall-1',
          title: '校园电子邮箱申请',
          statusName: '审核中',
          createdAt: now.subtract(const Duration(days: 2)),
        ),
        HomeEhallOrderItem(
          id: 'ehall-2',
          title: '在读证明办理',
          statusName: '待领取',
          createdAt: now.subtract(const Duration(days: 4)),
        ),
      ]),
    ),
    homeQuestionnairesProvider.overrideWithValue(
      const AsyncValue.data([
        HomeQuestionnaireItem(
          id: 'q-1',
          title: '2027 年寒假去向统计问卷',
          timeRange: '2026-12-25 至 2027-01-10',
          statusName: '待填写',
        ),
        HomeQuestionnaireItem(
          id: 'q-2',
          title: '本科生宿舍安全自查问卷',
          timeRange: '2026-12-20 至 2027-01-05',
          statusName: '待填写',
        ),
      ]),
    ),
    scoreProvider.overrideWith(_MockScoreNotifier.new),
    timetableStatusProvider.overrideWith(_MockTimetableStatusNotifier.new),
  ];
}
