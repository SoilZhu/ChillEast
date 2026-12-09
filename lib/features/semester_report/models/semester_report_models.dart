import 'package:flutter/foundation.dart';

/// 课表维度统计结果。
@immutable
class SemesterCourseStats {
  final int earlyEightCount;
  final int eveningClassCount;
  final int weekendClassCount;
  final int totalPeriods;
  final int totalSessions;
  final String? topClassroom;
  final List<String> debugDetails;

  const SemesterCourseStats({
    required this.earlyEightCount,
    required this.eveningClassCount,
    required this.weekendClassCount,
    required this.totalPeriods,
    required this.totalSessions,
    this.topClassroom,
    this.debugDetails = const [],
  });

  /// 按每小节 45 分钟换算总学时（小时）。
  double get totalHours => totalPeriods * 45.0 / 60.0;
}

/// 校园卡消费维度统计结果。
@immutable
class SemesterTransactionStats {
  final double totalConsumeAmount;
  final int consumeCount;
  final String? topMerchant;
  final int topMerchantCount;
  final String? latestConsumeTime;
  final List<String> debugDetails;

  const SemesterTransactionStats({
    required this.totalConsumeAmount,
    required this.consumeCount,
    this.topMerchant,
    this.topMerchantCount = 0,
    this.latestConsumeTime,
    this.debugDetails = const [],
  });
}

/// 后勤/校务报修维度统计结果。
@immutable
class SemesterRepairStats {
  final int repairCount;
  final String? topCategory;
  final List<String> debugDetails;

  const SemesterRepairStats({
    required this.repairCount,
    this.topCategory,
    this.debugDetails = const [],
  });
}

/// 图书馆预约维度统计结果。
@immutable
class SemesterLibraryStats {
  final int reserveCount;
  final double totalHours;

  const SemesterLibraryStats({
    required this.reserveCount,
    required this.totalHours,
  });
}

/// 作业完成维度统计结果。
@immutable
class SemesterHomeworkStats {
  final int completedCount;
  final int totalCount;

  const SemesterHomeworkStats({
    required this.completedCount,
    required this.totalCount,
  });
}

/// 校园通知维度统计结果。
@immutable
class SemesterNoticeStats {
  final int totalCount;
  final int readCount;

  const SemesterNoticeStats({
    required this.totalCount,
    required this.readCount,
  });

  int get readPercent =>
      totalCount == 0 ? 0 : ((readCount * 100) / totalCount).round();
}

/// 学期回顾聚合数据快照。
@immutable
class SemesterReportData {
  final String semesterLabel;
  final DateTime startDate;
  final DateTime endDate;
  final int currentWeek;
  final String? studentName;
  final SemesterCourseStats? courseStats;
  final SemesterTransactionStats? transactionStats;
  final SemesterRepairStats? repairStats;
  final SemesterLibraryStats? libraryStats;
  final SemesterHomeworkStats? homeworkStats;
  final SemesterNoticeStats? noticeStats;
  final List<String> failedSections;

  const SemesterReportData({
    required this.semesterLabel,
    required this.startDate,
    required this.endDate,
    required this.currentWeek,
    this.studentName,
    this.courseStats,
    this.transactionStats,
    this.repairStats,
    this.libraryStats,
    this.homeworkStats,
    this.noticeStats,
    this.failedSections = const [],
  });
}
