import '../models/home_feed_models.dart';

class FeedSorter {
  static const List<String> defaultFeedOrder = [
    'feed_quick',
    'feed_library',
    'feed_agenda',
    'feed_homework',
    'feed_leave',
    'feed_repair',
    'feed_ehall_order',
    'feed_questionnaire',
    'feed_electricity',
    'feed_campus_card',
  ];

  static const List<String> baselineWithoutQuick = [
    'feed_library',
    'feed_agenda',
    'feed_homework',
    'feed_leave',
    'feed_repair',
    'feed_ehall_order',
    'feed_questionnaire',
    'feed_electricity',
    'feed_campus_card',
  ];

  /// 根据自动排序规则计算信息流项 ID 列表
  static List<String> sortFeedItems({
    required bool autoSort,
    required List<String> manualOrder,
    required bool hasLibraryP0,
    required bool hasLeaveP1,
    required bool hasAgendaP2,
    required bool hasHomeworkP3,
    required bool hasBalanceP4,
  }) {
    if (!autoSort) {
      return manualOrder;
    }

    final boosted = <MapEntry<String, int>>[];
    if (hasLibraryP0) boosted.add(const MapEntry('feed_library', 0));
    if (hasLeaveP1) boosted.add(const MapEntry('feed_leave', 1));
    if (hasAgendaP2) boosted.add(const MapEntry('feed_agenda', 2));
    if (hasHomeworkP3) boosted.add(const MapEntry('feed_homework', 3));
    if (hasBalanceP4) boosted.add(const MapEntry('feed_electricity', 4));

    boosted.sort((a, b) => a.value.compareTo(b.value));
    final boostedIds = boosted.map((e) => e.key).toList();

    final remaining = baselineWithoutQuick
        .where((id) => !boostedIds.contains(id))
        .toList();

    return ['feed_quick', ...boostedIds, ...remaining];
  }

  /// 规则 1: 如果当前时间是图书馆被预约时间的前10分钟-后20分钟，则优先级为 p0
  static bool checkLibraryP0({
    required List<HomeLibraryReserveItem> reserves,
    DateTime? currentTime,
  }) {
    final now = currentTime ?? DateTime.now();
    for (final reserve in reserves) {
      if (reserve.isCancelledOrCompleted) continue;
      final start = reserve.startTime;
      final windowStart = start.subtract(const Duration(minutes: 10));
      final windowEnd = start.add(const Duration(minutes: 20));
      if (!now.isBefore(windowStart) && !now.isAfter(windowEnd)) {
        return true;
      }
    }
    return false;
  }

  /// 规则 2: 如果当前时间是有请假申请通过，并且在结束时间前，则优先级为 p1
  static bool checkLeaveP1({
    required List<HomeLeaveItem> leaves,
    DateTime? currentTime,
  }) {
    final now = currentTime ?? DateTime.now();
    for (final record in leaves) {
      if (record.isRejected || !record.isApproved) continue;
      final endStr = record.endTime;
      if (endStr.isEmpty) continue;
      final end = DateTime.tryParse(endStr) ??
          DateTime.tryParse(endStr.replaceFirst(' ', 'T'));
      if (end != null && now.isBefore(end)) {
        return true;
      }
    }
    return false;
  }

  /// 规则 3: 如果当前时间是上课/考试前60分钟，日程放在这里的优先级是 p2
  static bool checkAgendaP2({
    required List<HomeCourseItem> courses,
    required List<HomeExamItem> exams,
    DateTime? previewDate,
    DateTime? currentTime,
  }) {
    final now = currentTime ?? DateTime.now();
    final targetDate = previewDate ?? now;

    for (final course in courses) {
      final parts = course.startTimeText.split(':');
      if (parts.length == 2) {
        final hour = int.tryParse(parts[0]);
        final minute = int.tryParse(parts[1]);
        if (hour != null && minute != null) {
          final courseStart = DateTime(
            targetDate.year,
            targetDate.month,
            targetDate.day,
            hour,
            minute,
          );
          final windowStart = courseStart.subtract(const Duration(minutes: 60));
          if (!now.isBefore(windowStart) && !now.isAfter(courseStart)) {
            return true;
          }
        }
      }
    }

    for (final exam in exams) {
      if (!exam.isCurrentSemester) continue;
      final examStart = exam.time;
      if (examStart == null) continue;
      final windowStart = examStart.subtract(const Duration(minutes: 60));
      if (!now.isBefore(windowStart) && !now.isAfter(examStart)) {
        return true;
      }
    }

    return false;
  }

  /// 规则 4: 如果当前时间是作业截止前48小时，作业放在这里的优先级是 p3
  static bool checkHomeworkP3({
    required List<HomeHomeworkItem> homeworks,
    DateTime? currentTime,
  }) {
    final now = currentTime ?? DateTime.now();
    for (final hw in homeworks) {
      if (!hw.isPending || hw.endTime == null) continue;
      final windowStart = hw.endTime!.subtract(const Duration(hours: 48));
      if (!now.isBefore(windowStart) && !now.isAfter(hw.endTime!)) {
        return true;
      }
    }
    return false;
  }

  /// 规则 5: 如果电费余额<=10，那么余额卡片放在这里的优先级是 p4
  static bool checkBalanceP4({
    required HomeBalanceData balance,
  }) {
    final val = balance.electricityBalance;
    return val != null && val <= 10.0;
  }
}
