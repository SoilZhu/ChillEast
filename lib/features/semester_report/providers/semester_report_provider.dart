import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/adapters/host_ports_adapters.dart';
import '../services/semester_report_collector.dart';

/// 可由 app 层覆写，注入本地已缓存的课表与 `firstWeekMonday`，避免跨 feature 直接依赖。
final semesterReportLocalTimetableProvider =
    Provider<LocalTimetableLoader?>((ref) => null);

/// 预留：待 chilleast_core 补齐图书馆历史预约接口后，在 app 层注入实现。
final semesterReportLibraryStatsProvider =
    Provider<LibraryStatsLoader?>((ref) => null);

/// 可由 app 层覆写，在进入学期回顾时标记当前学期已查看。
final semesterReportMarkViewedProvider =
    Provider<Future<void> Function()?>((ref) => null);

/// 学期回顾收集器 Provider。
final semesterReportCollectorProvider = Provider<SemesterReportCollector>((ref) {
  return SemesterReportCollector(
    api: ref.watch(campusApiProvider),
    localTimetableLoader: ref.watch(semesterReportLocalTimetableProvider),
    libraryStatsLoader: ref.watch(semesterReportLibraryStatsProvider),
  );
});
