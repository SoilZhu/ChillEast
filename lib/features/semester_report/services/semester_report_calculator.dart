import 'package:chilleast_core/chilleast_core.dart';

import '../models/semester_report_models.dart';

/// 纯计算逻辑：将课表、消费流水、报修订单聚合为学期回顾统计指标。
class SemesterReportCalculator {
  const SemesterReportCalculator._();

  /// 解析 `CourseModel.weeks`（如 `"1-16(周)"`、`"1-15(单)"`、`"2,4,6-10(双)"`）
  /// 返回实际开课的周次集合（限制在 `1..maxWeek`）。
  static Set<int> parseWeeks(String rawWeeks, {int maxWeek = 20}) {
    final result = <int>{};
    if (rawWeeks.trim().isEmpty || maxWeek < 1) return result;

    final isOddOnly = rawWeeks.contains('单');
    final isEvenOnly = rawWeeks.contains('双');

    // 去除括号及中文标注，保留数字、逗号和连字符
    final cleaned = rawWeeks
        .replaceAll(RegExp(r'\([^)]*\)'), '')
        .replaceAll(RegExp(r'（[^）]*）'), '')
        .replaceAll('周', '')
        .trim();

    for (final segment in cleaned.split(RegExp(r'[,，、\s]+'))) {
      final part = segment.trim();
      if (part.isEmpty) continue;

      if (part.contains('-')) {
        final bounds = part.split('-');
        if (bounds.length >= 2) {
          final start = int.tryParse(bounds[0].trim());
          final end = int.tryParse(bounds[1].trim());
          if (start != null && end != null && start <= end) {
            for (var w = start; w <= end && w <= maxWeek; w++) {
              if (w < 1) continue;
              if (isOddOnly && w.isEven) continue;
              if (isEvenOnly && w.isOdd) continue;
              result.add(w);
            }
          }
        }
      } else {
        final single = int.tryParse(part);
        if (single != null && single >= 1 && single <= maxWeek) {
          if (isOddOnly && single.isEven) continue;
          if (isEvenOnly && single.isOdd) continue;
          result.add(single);
        }
      }
    }
    return result;
  }

  /// 统计本学期上课维度数据（截至 [upToWeek] 周，默认 20 周）。
  static SemesterCourseStats computeCourseStats(
    List<CourseModel> courses, {
    int upToWeek = 20,
  }) {
    final effectiveMaxWeek = upToWeek.clamp(1, 25);
    var earlyEightCount = 0;
    var eveningClassCount = 0;
    var weekendClassCount = 0;
    var totalPeriods = 0;
    var totalSessions = 0;
    final classroomFrequency = <String, int>{};
    final debugDetails = <String>[];

    for (final course in courses) {
      final weeks = parseWeeks(course.weeks, maxWeek: effectiveMaxWeek);
      if (weeks.isEmpty) continue;

      final weekCount = weeks.length;
      final periodSpan =
          (course.endPeriod - course.startPeriod + 1).clamp(1, 12);

      totalSessions += weekCount;
      totalPeriods += weekCount * periodSpan;

      if (course.startPeriod == 1) {
        earlyEightCount += weekCount;
      }
      if (course.endPeriod >= 9) {
        eveningClassCount += weekCount;
      }
      if (course.dayOfWeek >= 6) {
        weekendClassCount += weekCount;
      }

      final room = course.classroom.trim();
      if (room.isNotEmpty) {
        classroomFrequency[room] = (classroomFrequency[room] ?? 0) + weekCount;
      }

      debugDetails.add(
        '${course.name} · 周${course.dayOfWeek} '
        '${course.startPeriod}-${course.endPeriod}节 · '
        '${course.weeks}（计$weekCount周）',
      );
    }

    String? topClassroom;
    var topCount = 0;
    classroomFrequency.forEach((room, count) {
      if (count > topCount) {
        topCount = count;
        topClassroom = room;
      }
    });

    return SemesterCourseStats(
      earlyEightCount: earlyEightCount,
      eveningClassCount: eveningClassCount,
      weekendClassCount: weekendClassCount,
      totalPeriods: totalPeriods,
      totalSessions: totalSessions,
      topClassroom: topClassroom,
      debugDetails: debugDetails,
    );
  }

  /// 统计本学期校园卡消费流水。
  static SemesterTransactionStats computeTransactionStats(
    List<TransactionRecord> records,
  ) {
    var totalAmount = 0.0;
    var count = 0;
    final merchantCounts = <String, int>{};
    final merchantAmounts = <String, double>{};

    DateTime? latestTimeOfDayRef;
    var latestScore = -1;
    String? latestTimeLabel;

    for (final record in records) {
      final parsedAmount = double.tryParse(record.amount.trim());
      if (parsedAmount == null) continue;
      final absAmount = parsedAmount.abs();
      if (absAmount <= 0) continue;

      totalAmount += absAmount;
      count += 1;

      final merchant = record.merchantName.trim();
      if (merchant.isNotEmpty) {
        merchantCounts[merchant] = (merchantCounts[merchant] ?? 0) + 1;
        merchantAmounts[merchant] =
            (merchantAmounts[merchant] ?? 0.0) + absAmount;
      }

      final dt = _tryParseDateTime(record.time);
      if (dt != null) {
        // 将凌晨 00:00-04:00 视作深夜延续，排在 23:59 之后，更符合“最晚一顿夜宵”直觉
        final adjustedMinutes =
            (dt.hour < 4 ? dt.hour + 24 : dt.hour) * 60 + dt.minute;
        if (adjustedMinutes > latestScore) {
          latestScore = adjustedMinutes;
          latestTimeOfDayRef = dt;
          latestTimeLabel =
              '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
        }
      }
    }

    String? topMerchant;
    var topMerchantCount = 0;
    merchantCounts.forEach((name, c) {
      if (c > topMerchantCount) {
        topMerchantCount = c;
        topMerchant = name;
      }
    });

    // 若没有任何夜晚消费记录，latestTimeOfDayRef 仍可能为白天的最晚记录；保持诚实展示即可
    if (latestTimeOfDayRef == null) {
      latestTimeLabel = null;
    }

    final sortedMerchants = merchantCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final debugDetails = sortedMerchants
        .take(12)
        .map(
          (e) =>
              '${e.key} · ${e.value}次 · ¥${(merchantAmounts[e.key] ?? 0).toStringAsFixed(2)}',
        )
        .toList();

    return SemesterTransactionStats(
      totalConsumeAmount: totalAmount,
      consumeCount: count,
      topMerchant: topMerchant,
      topMerchantCount: topMerchantCount,
      latestConsumeTime: latestTimeLabel,
      debugDetails: debugDetails,
    );
  }

  /// 统计时间窗口内的报修记录。
  static SemesterRepairStats computeRepairStats(
    List<RepairOrder> orders, {
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59);

    var count = 0;
    final categoryCounts = <String, int>{};
    final debugDetails = <String>[];

    for (final order in orders) {
      final created = order.createdAt;
      if (created == null || created.isBefore(start) || created.isAfter(end)) {
        continue;
      }
      count += 1;
      final cat = order.catalog.trim();
      if (cat.isNotEmpty) {
        categoryCounts[cat] = (categoryCounts[cat] ?? 0) + 1;
      }
      final dateStr = _formatYmd(created);
      final title = order.title.trim().isNotEmpty ? order.title.trim() : order.description.trim();
      debugDetails.add('$dateStr · ${cat.isNotEmpty ? cat : '报修'} · $title');
    }

    String? topCategory;
    var topCount = 0;
    categoryCounts.forEach((cat, c) {
      if (c > topCount) {
        topCount = c;
        topCategory = cat;
      }
    });

    return SemesterRepairStats(
      repairCount: count,
      topCategory: topCategory,
      debugDetails: debugDetails,
    );
  }

  /// 统计时间窗口内的图书馆预约次数与实际学习时长（小时）。
  static SemesterLibraryStats computeLibraryStats(
    List<LibraryReserveModel> records, {
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59);

    var count = 0;
    var totalLearnMs = 0;
    for (final record in records) {
      if (record.startTime.isBefore(start) || record.startTime.isAfter(end)) {
        continue;
      }
      count += 1;
      totalLearnMs += record.learnDurationMs;
    }

    return SemesterLibraryStats(
      reserveCount: count,
      totalHours: totalLearnMs / 3600000.0,
    );
  }

  /// 统计时间窗口内已完成的作业数（`completed` 或 `archived`）。
  static SemesterHomeworkStats computeHomeworkStats(
    List<HomeworkModel> items, {
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59);

    var totalCount = 0;
    var completedCount = 0;
    for (final item in items) {
      final refTime = item.createdAt ?? item.endTime;
      if (refTime != null &&
          (refTime.isBefore(start) || refTime.isAfter(end))) {
        continue;
      }
      totalCount += 1;
      if (item.status == HomeworkStatus.completed ||
          item.status == HomeworkStatus.archived) {
        completedCount += 1;
      }
    }

    return SemesterHomeworkStats(
      completedCount: completedCount,
      totalCount: totalCount,
    );
  }

  /// 统计时间窗口内收到的通知数及已读数。
  static SemesterNoticeStats computeNoticeStats(
    List<MessageModel> messages, {
    required DateTime startDate,
    required DateTime endDate,
  }) {
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59);

    var totalCount = 0;
    var readCount = 0;
    for (final msg in messages) {
      final sent = _tryParseDateTime(msg.sendTime);
      if (sent == null || sent.isBefore(start) || sent.isAfter(end)) {
        continue;
      }
      totalCount += 1;
      if (msg.isRead) {
        readCount += 1;
      }
    }

    return SemesterNoticeStats(
      totalCount: totalCount,
      readCount: readCount,
    );
  }

  /// 按自然月切分时间范围，避免校园卡流水单次查询跨度过大被截断或超时。
  static List<({String beginDate, String endDate})> splitMonthlyRanges(
    DateTime startDate,
    DateTime endDate,
  ) {
    final start = DateTime(startDate.year, startDate.month, startDate.day);
    final end = DateTime(endDate.year, endDate.month, endDate.day);
    if (end.isBefore(start)) return const [];

    final ranges = <({String beginDate, String endDate})>[];
    var cursor = start;
    while (!cursor.isAfter(end)) {
      final monthEnd = DateTime(cursor.year, cursor.month + 1, 0);
      final chunkEnd = monthEnd.isBefore(end) ? monthEnd : end;
      ranges.add((
        beginDate: _formatYmd(cursor),
        endDate: _formatYmd(chunkEnd),
      ));
      cursor = chunkEnd.add(const Duration(days: 1));
    }
    return ranges;
  }

  static String _formatYmd(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime? _tryParseDateTime(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final normalized = trimmed.replaceAll('/', '-');
    return DateTime.tryParse(normalized);
  }
}
