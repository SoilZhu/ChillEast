import 'dart:async';

import 'package:chilleast_core/chilleast_core.dart';

import '../models/semester_report_models.dart';
import 'semester_report_calculator.dart';

typedef LocalTimetableLoader
    = Future<({List<CourseModel> courses, DateTime? firstWeekMonday})>
        Function();

typedef LibraryStatsLoader = Future<SemesterLibraryStats?> Function(
  DateTime startDate,
  DateTime endDate,
);

/// 学期回顾并发数据收集器：
/// - 优先读取本地课表缓存，零网络延迟；
/// - 校园卡流水按自然月分片并发拉取，避免长区间被截断；
/// - 各子系统独立 try/catch 与超时控制，单域失败不影响整体出图。
class SemesterReportCollector {
  final CampusApi api;
  final LocalTimetableLoader? localTimetableLoader;
  final LibraryStatsLoader? libraryStatsLoader;
  final Duration domainTimeout;

  const SemesterReportCollector({
    required this.api,
    this.localTimetableLoader,
    this.libraryStatsLoader,
    this.domainTimeout = const Duration(seconds: 10),
  });

  static int computeWeekNumber(DateTime firstWeekMonday, DateTime now) {
    final start = DateTime(
      firstWeekMonday.year,
      firstWeekMonday.month,
      firstWeekMonday.day,
    );
    final target = DateTime(now.year, now.month, now.day);
    final diffDays = target.difference(start).inDays;
    if (diffDays < 0) return 1;
    return (diffDays ~/ 7) + 1;
  }

  static DateTime inferDefaultSemesterStart(DateTime now) {
    // 秋季学期通常 9 月初开学，春季学期通常 2 月底/3 月初开学
    if (now.month >= 8 || now.month == 1) {
      final year = now.month == 1 ? now.year - 1 : now.year;
      return DateTime(year, 9, 1);
    }
    return DateTime(now.year, 2, 24);
  }

  static String inferSemesterLabel(DateTime startDate) {
    if (startDate.month >= 8) {
      return '${startDate.year}-${startDate.year + 1}-1';
    }
    return '${startDate.year - 1}-${startDate.year}-2';
  }

  Future<SemesterReportData> collect({
    String? studentId,
    String? studentName,
    DateTime? now,
    void Function(String message)? onProgress,
  }) async {
    final currentTime = now ?? DateTime.now();
    final failedSections = <String>[];

    onProgress?.call('正在翻阅你的课表足迹…');
    var courses = <CourseModel>[];
    DateTime? firstWeekMonday;

    if (localTimetableLoader != null) {
      try {
        final local = await localTimetableLoader!();
        courses = local.courses;
        firstWeekMonday = local.firstWeekMonday;
      } catch (_) {}
    }

    if (courses.isEmpty) {
      try {
        final fetched = await api.timetable
            .fetchSemesterTimetable(firstWeekMonday: firstWeekMonday)
            .timeout(domainTimeout);
        courses = fetched.courses;
        firstWeekMonday ??= fetched.firstWeekMonday;
      } catch (_) {
        failedSections.add('timetable');
      }
    }

    final startDate =
        firstWeekMonday ?? inferDefaultSemesterStart(currentTime);
    final endDate = currentTime;
    final currentWeek = computeWeekNumber(startDate, currentTime);

    final courseStats = courses.isNotEmpty
        ? SemesterReportCalculator.computeCourseStats(
            courses,
            upToWeek: currentWeek.clamp(1, 20),
          )
        : null;

    onProgress?.call('正在汇总校园卡消费与生活记录…');

    final transactionFuture = _fetchTransactions(
      startDate: startDate,
      endDate: endDate,
      failedSections: failedSections,
    );
    final repairFuture = _fetchRepairs(
      startDate: startDate,
      endDate: endDate,
      failedSections: failedSections,
    );
    final libraryFuture = _fetchLibrary(
      startDate: startDate,
      endDate: endDate,
      failedSections: failedSections,
    );
    final homeworkFuture = _fetchHomework(
      studentId: studentId,
      startDate: startDate,
      endDate: endDate,
      failedSections: failedSections,
    );
    final noticeFuture = _fetchNotices(
      startDate: startDate,
      endDate: endDate,
      failedSections: failedSections,
    );

    final results = await Future.wait([
      transactionFuture,
      repairFuture,
      libraryFuture,
      homeworkFuture,
      noticeFuture,
    ]);

    return SemesterReportData(
      semesterLabel: inferSemesterLabel(startDate),
      startDate: startDate,
      endDate: endDate,
      currentWeek: currentWeek,
      studentName: studentName,
      courseStats: courseStats,
      transactionStats: results[0] as SemesterTransactionStats?,
      repairStats: results[1] as SemesterRepairStats?,
      libraryStats: results[2] as SemesterLibraryStats?,
      homeworkStats: results[3] as SemesterHomeworkStats?,
      noticeStats: results[4] as SemesterNoticeStats?,
      failedSections: failedSections,
    );
  }

  Future<SemesterTransactionStats?> _fetchTransactions({
    required DateTime startDate,
    required DateTime endDate,
    required List<String> failedSections,
  }) async {
    final ranges = SemesterReportCalculator.splitMonthlyRanges(
      startDate,
      endDate,
    );
    if (ranges.isEmpty) return null;

    final allRecords = <TransactionRecord>[];
    final seenKeys = <String>{};
    var anySucceeded = false;

    final chunkFutures = ranges.map((range) async {
      try {
        final records = await api.transactions
            .queryTransactions(
              beginDate: range.beginDate,
              endDate: range.endDate,
              tradeType: TransactionType.consume.value,
            )
            .timeout(domainTimeout);
        anySucceeded = true;
        return records;
      } catch (_) {
        return const <TransactionRecord>[];
      }
    });

    final chunkResults = await Future.wait(chunkFutures);
    for (final list in chunkResults) {
      for (final record in list) {
        final key = '${record.time}|${record.merchantName}|${record.amount}';
        if (seenKeys.add(key)) {
          allRecords.add(record);
        }
      }
    }

    if (!anySucceeded) {
      failedSections.add('transaction');
      return null;
    }

    return SemesterReportCalculator.computeTransactionStats(allRecords);
  }

  Future<SemesterRepairStats?> _fetchRepairs({
    required DateTime startDate,
    required DateTime endDate,
    required List<String> failedSections,
  }) async {
    try {
      final results = await Future.wait([
        api.repair
            .fetchOrders(ongoing: true, pageSize: 100)
            .timeout(domainTimeout),
        api.repair
            .fetchOrders(ongoing: false, pageSize: 100)
            .timeout(domainTimeout),
      ]);
      final byId = <String, RepairOrder>{};
      for (final list in results) {
        for (final order in list) {
          byId[order.id] = order;
        }
      }
      return SemesterReportCalculator.computeRepairStats(
        byId.values.toList(),
        startDate: startDate,
        endDate: endDate,
      );
    } catch (_) {
      failedSections.add('repair');
      return null;
    }
  }

  Future<SemesterLibraryStats?> _fetchLibrary({
    required DateTime startDate,
    required DateTime endDate,
    required List<String> failedSections,
  }) async {
    try {
      if (libraryStatsLoader != null) {
        return await libraryStatsLoader!(startDate, endDate)
            .timeout(domainTimeout);
      }
      final records = await api.library
          .fetchReserveHistory(since: startDate)
          .timeout(domainTimeout);
      return SemesterReportCalculator.computeLibraryStats(
        records,
        startDate: startDate,
        endDate: endDate,
      );
    } catch (_) {
      failedSections.add('library');
      return null;
    }
  }

  Future<SemesterHomeworkStats?> _fetchHomework({
    required String? studentId,
    required DateTime startDate,
    required DateTime endDate,
    required List<String> failedSections,
  }) async {
    final uid = studentId?.trim() ?? '';
    if (uid.isEmpty) return null;
    try {
      final items = await api.homework
          .fetchHomeworkList(studentId: uid)
          .timeout(domainTimeout);
      return SemesterReportCalculator.computeHomeworkStats(
        items,
        startDate: startDate,
        endDate: endDate,
      );
    } catch (_) {
      failedSections.add('homework');
      return null;
    }
  }

  Future<SemesterNoticeStats?> _fetchNotices({
    required DateTime startDate,
    required DateTime endDate,
    required List<String> failedSections,
  }) async {
    try {
      final allMessages = <MessageModel>[];
      final seenIds = <String>{};
      String? lastValue;

      for (var page = 0; page < 20; page++) {
        final result = await api.notices
            .fetchMessageList(
              lastValue: lastValue,
              year: endDate.year,
            )
            .timeout(domainTimeout);
        if (result.messages.isEmpty) break;

        var reachedCutoff = false;
        for (final msg in result.messages) {
          final sent = DateTime.tryParse(msg.sendTime.replaceAll('/', '-'));
          if (sent != null && sent.isBefore(startDate)) {
            reachedCutoff = true;
            continue;
          }
          final key = '${msg.idCode}|${msg.sendTime}|${msg.title}';
          if (seenIds.add(key)) {
            allMessages.add(msg);
          }
        }

        if (reachedCutoff ||
            !result.hasMore ||
            result.nextLastValue == null ||
            result.nextLastValue == lastValue) {
          break;
        }
        lastValue = result.nextLastValue;
      }

      return SemesterReportCalculator.computeNoticeStats(
        allMessages,
        startDate: startDate,
        endDate: endDate,
      );
    } catch (_) {
      failedSections.add('notice');
      return null;
    }
  }
}
