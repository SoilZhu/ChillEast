import 'package:logger/logger.dart';
import '../../../core/platform/file_export_helper.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../models/timetable_agenda_item.dart';
import '../services/timetable_rule_service.dart';
import '../services/timetable_storage.dart';
import '../utils/date_calculator.dart';
import '../utils/week_parser.dart';

/// Pure helpers for building the timetable agenda timeline, computing scroll
/// offsets, and exporting/sharing the timetable ICS file.
class TimetableAgendaController {
  static final Logger _logger = Logger();

  /// Builds the sorted agenda timeline across weeks 1..25 plus pre-semester exams.
  static ({
    List<MapEntry<DateTime, List<CourseModel>>> timeline,
    int todayIndex,
  }) buildAgendaTimeline({
    required DateTime firstWeekMonday,
    required List<CourseModel> courses,
    required List<TimetableAgendaItem> externalItems,
  }) {
    final Map<DateTime, List<CourseModel>> grouped = {};
    final examItems = externalItems
        .where((e) => e.kind == TimetableAgendaItemKind.exam)
        .toList();
    final homeworkItems = externalItems
        .where((h) => h.kind == TimetableAgendaItemKind.homework)
        .toList();

    // 遍历 1 到 25 周（通常学期长度）
    for (int w = 1; w <= 25; w++) {
      for (int d = 1; d <= 7; d++) {
        final date = DateCalculator.calculateDate(
          firstWeekMonday: firstWeekMonday,
          weekNumber: w,
          dayOfWeek: d,
        );
        final dayKey = DateTime(date.year, date.month, date.day);

        final dayCourses = courses.where((c) {
          if (c.dayOfWeek != d) return false;
          final weeks = WeekParser.parseWeeks(c.weeks);
          return weeks.contains(w);
        }).toList();

        final hasHomework = homeworkItems.any((h) =>
            h.isPending &&
            h.time != null &&
            h.time?.year == dayKey.year &&
            h.time?.month == dayKey.month &&
            h.time?.day == dayKey.day);

        final hasExam = examItems.any((e) =>
            !e.isExpired &&
            e.isCurrentSemester &&
            e.time != null &&
            e.time!.year == dayKey.year &&
            e.time!.month == dayKey.month &&
            e.time!.day == dayKey.day);

        if (dayCourses.isNotEmpty || hasHomework || hasExam) {
          dayCourses.sort((a, b) => a.startPeriod.compareTo(b.startPeriod));
          grouped[dayKey] = dayCourses;
        }
      }
    }

    // 补充可能处于开学前夕（如开学补考）的本学期考试日期
    for (final e in examItems) {
      if (e.isExpired) continue;
      if (!e.isCurrentSemester) continue;
      if (e.time == null) continue;
      final dayKey = DateTime(e.time!.year, e.time!.month, e.time!.day);
      grouped.putIfAbsent(dayKey, () => []);
    }

    final sortedEntries = grouped.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    int closestIndex = -1;

    for (int i = 0; i < sortedEntries.length; i++) {
      if (!sortedEntries[i].key.isBefore(today)) {
        closestIndex = i;
        break;
      }
    }

    return (timeline: sortedEntries, todayIndex: closestIndex);
  }

  /// Computes the vertical scroll offset to reach [todayIndex] in the agenda list.
  static double computeTodayScrollOffset({
    required List<MapEntry<DateTime, List<CourseModel>>> timeline,
    required int todayIndex,
    required List<TimetableAgendaItem> externalItems,
  }) {
    double offset = 0;
    for (int i = 0; i < todayIndex && i < timeline.length; i++) {
      // 月份标题高度 (40px)
      if (i == 0 || timeline[i].key.month != timeline[i - 1].key.month) {
        offset += 40.0;
      }
      final date = timeline[i].key;
      final courseCount = timeline[i].value.length;
      final examCount = externalItems
          .where((e) =>
              e.kind == TimetableAgendaItemKind.exam &&
              !e.isExpired &&
              e.isCurrentSemester &&
              e.time != null &&
              e.time!.year == date.year &&
              e.time!.month == date.month &&
              e.time!.day == date.day)
          .length;
      final homeworkCount = externalItems
          .where((h) =>
              h.kind == TimetableAgendaItemKind.homework &&
              h.isPending &&
              h.time != null &&
              h.time?.year == date.year &&
              h.time?.month == date.month &&
              h.time?.day == date.day)
          .length;

      // 精确卡片高度：课程卡片 64px (60+4), 考试卡片 65px (61+4), 作业卡片 61px (57+4)
      final rightContentHeight =
          courseCount * 64.0 + examCount * 65.0 + homeworkCount * 61.0;
      // 左侧日期栏固定高度 56px (Text 16px + SizedBox 4px + Circle 36px)
      final rowHeight = rightContentHeight > 56.0 ? rightContentHeight : 56.0;
      // 区域底部外边距 24px
      offset += rowHeight + 24.0;
    }
    return offset;
  }

  /// Regenerates ICS with all rules applied and shares the file via share_plus.
  static Future<void> shareTimetableIcs({
    required TimetableStorage storage,
    required String fileNotFoundMessage,
    required String shareText,
    TimetableRuleService? ruleService,
  }) async {
    try {
      await (ruleService ?? TimetableRuleService()).applyRulesAndRegenerate();
    } catch (e) {
      _logger.w('Regenerating rules before sharing failed: $e');
    }

    final content = await storage.readTimetableIcsContent();
    if (content == null || content.isEmpty) {
      throw Exception(fileNotFoundMessage);
    }

    await exportAndShareTextFile(
      fileName: 'chilleast-timetable.ics',
      content: content,
      mimeType: 'text/calendar',
      text: shareText,
    );
  }
}
