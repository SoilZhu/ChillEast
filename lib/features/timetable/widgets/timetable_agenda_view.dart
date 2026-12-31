import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../models/timetable_agenda_item.dart';
import '../utils/course_color_utils.dart';
import '../utils/date_calculator.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';

/// Scrollable agenda list displaying courses, exams, and pending homework
/// grouped by date and month.
class TimetableAgendaView extends ConsumerWidget {
  final List<MapEntry<DateTime, List<CourseModel>>> agendaTimeline;
  final ScrollController scrollController;
  final DateTime? firstWeekMonday;

  const TimetableAgendaView({
    super.key,
    required this.agendaTimeline,
    required this.scrollController,
    required this.firstWeekMonday,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (agendaTimeline.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.event_busy_rounded,
              size: 48,
              color: Theme.of(context).hintColor.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 16),
            Text(
              context.l10n.noCoursesThisSemester,
              style: TextStyle(color: Theme.of(context).hintColor),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: scrollController,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: agendaTimeline.length,
      itemBuilder: (context, index) {
        final entry = agendaTimeline[index];
        final bool showMonth = index == 0 ||
            entry.key.month != agendaTimeline[index - 1].key.month;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (showMonth) _buildMonthHeader(context, entry.key.month),
            _buildAgendaDaySection(context, ref, entry.key, entry.value),
          ],
        );
      },
    );
  }

  Widget _buildMonthHeader(BuildContext context, int month) {
    final months = [
      context.l10n.month1,
      context.l10n.month2,
      context.l10n.month3,
      context.l10n.month4,
      context.l10n.month5,
      context.l10n.month6,
      context.l10n.month7,
      context.l10n.month8,
      context.l10n.month9,
      context.l10n.month10,
      context.l10n.month11,
      context.l10n.month12,
    ];
    return Container(
      height: 40,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.only(top: 0, left: 62, bottom: 12),
      child: Text(
        months[month - 1],
        style: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.white
              : const Color(0xFF202124),
          height: 1.0,
        ),
      ),
    );
  }

  Widget _buildAgendaDaySection(
    BuildContext context,
    WidgetRef ref,
    DateTime date,
    List<CourseModel> courses,
  ) {
    final weekDays = [
      context.l10n.weekdayMon,
      context.l10n.weekdayTue,
      context.l10n.weekdayWed,
      context.l10n.weekdayThu,
      context.l10n.weekdayFri,
      context.l10n.weekdaySat,
      context.l10n.weekdaySun,
    ];
    final dayName = weekDays[date.weekday - 1];
    final now = DateTime.now();
    final isToday =
        date.year == now.year && date.month == now.month && date.day == now.day;

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 左侧日期栏
          SizedBox(
            width: 50,
            child: Column(
              children: [
                Text(
                  dayName,
                  style: TextStyle(
                    color: isToday
                        ? Theme.of(context).primaryColor
                        : (Theme.of(context).brightness == Brightness.dark
                            ? Colors.white70
                            : Colors.grey[600]),
                    fontSize: 13,
                    fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: isToday
                        ? Theme.of(context).primaryColor
                        : Colors.transparent,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    '${date.day}',
                    style: TextStyle(
                      color: isToday
                          ? Colors.white
                          : Theme.of(context).textTheme.bodyLarge?.color,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // 右侧日程卡片列表（按开始/截止时间升序混排，同刻优先级：考试 > 作业 > 课程）
          Expanded(
            child: Column(
              children: _buildDaySortedItems(context, ref, date, courses),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCourseAgendaCard(CourseModel course) {
    final baseColor = CourseColorUtils.getColorForCourse(course.name);
    final startTime =
        DateCalculator.getSectionTime(course.startPeriod)['start']!;
    final endTime = DateCalculator.getSectionTime(course.endPeriod)['end']!;
    final timeRange =
        '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}-'
        '${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      height: 60,
      decoration: BoxDecoration(
        color: baseColor,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            course.name,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Text(
            [timeRange, course.classroom.trim(), course.teacher.trim()]
                .where((s) => s.isNotEmpty)
                .join(', '),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  static const int _fallbackMinutes = 24 * 60;

  static int _courseStartMinutes(CourseModel course) {
    if (course.startPeriod < 1 || course.startPeriod > 12) {
      return _fallbackMinutes;
    }
    final start = DateCalculator.getSectionTime(course.startPeriod)['start']!;
    return start.hour * 60 + start.minute;
  }

  List<Widget> _buildDaySortedItems(
    BuildContext context,
    WidgetRef ref,
    DateTime date,
    List<CourseModel> courses,
  ) {
    final items = ref.watch(timetableExternalAgendaItemsProvider);
    final entries = <_DayAgendaEntry>[];

    final dayExams = items
        .where((e) =>
            e.kind == TimetableAgendaItemKind.exam &&
            !e.isExpired &&
            e.isCurrentSemester &&
            e.time != null &&
            e.time!.year == date.year &&
            e.time!.month == date.month &&
            e.time!.day == date.day)
        .toList()
      ..sort((a, b) => a.time!.compareTo(b.time!));
    for (int i = 0; i < dayExams.length; i++) {
      final t = dayExams[i].time!;
      entries.add(_DayAgendaEntry(
        sortMinutes: t.hour * 60 + t.minute,
        priority: 0,
        orderIndex: i,
        widget: _buildExamAgendaTask(context, dayExams[i]),
      ));
    }

    final dayHomework = items
        .where((h) =>
            h.kind == TimetableAgendaItemKind.homework &&
            h.isPending &&
            h.time != null &&
            h.time!.year == date.year &&
            h.time!.month == date.month &&
            h.time!.day == date.day)
        .toList()
      ..sort((a, b) => a.time!.compareTo(b.time!));
    for (int i = 0; i < dayHomework.length; i++) {
      final t = dayHomework[i].time!;
      entries.add(_DayAgendaEntry(
        sortMinutes: t.hour * 60 + t.minute,
        priority: 1,
        orderIndex: i,
        widget: _buildHomeworkAgendaTask(context, dayHomework[i]),
      ));
    }

    for (int i = 0; i < courses.length; i++) {
      final course = courses[i];
      entries.add(_DayAgendaEntry(
        sortMinutes: _courseStartMinutes(course),
        priority: 2,
        orderIndex: i,
        widget: _buildCourseAgendaCard(course),
      ));
    }

    entries.sort((a, b) {
      final byTime = a.sortMinutes.compareTo(b.sortMinutes);
      if (byTime != 0) return byTime;
      final byPriority = a.priority.compareTo(b.priority);
      if (byPriority != 0) return byPriority;
      return a.orderIndex.compareTo(b.orderIndex);
    });

    return entries.map((e) => e.widget).toList();
  }

  Widget _buildExamAgendaTask(BuildContext context, TimetableAgendaItem item) {
    final timeStr =
        item.time != null ? DateFormat('HH:mm').format(item.time!) : '';
    final location = item.location?.trim() ?? '';
    final timeLocation = location.isNotEmpty ? '$timeStr @ $location' : timeStr;

    final title = item.title.trim();
    final course = item.courseName.trim();
    final displayTitle = course.isNotEmpty
        ? (title.isNotEmpty && title != course ? '$course · $title' : course)
        : title;

    final danger = context.appColors.danger;
    return _buildAgendaNoticeCard(
      context: context,
      item: item,
      icon: Icons.quiz_outlined,
      accentColor: danger,
      lightBackground: danger.withValues(alpha: 0.08),
      darkBackground: danger.withValues(alpha: 0.16),
      title: displayTitle,
      subtitle: timeLocation,
    );
  }

  Widget _buildHomeworkAgendaTask(
    BuildContext context,
    TimetableAgendaItem item,
  ) {
    final title = item.title.trim();
    final course = item.courseName.trim();
    final displayTitle = course.isNotEmpty
        ? (title.isNotEmpty && title != course ? '$course · $title' : course)
        : title;
    final deadlineText =
        '${context.l10n.deadlinePrefix} ${item.time != null ? DateFormat('HH:mm').format(item.time!) : context.l10n.noDeadline}';

    final warning = context.appColors.warning;
    return _buildAgendaNoticeCard(
      context: context,
      item: item,
      icon: Icons.assignment_late_outlined,
      accentColor: warning,
      lightBackground: warning.withValues(alpha: 0.10),
      darkBackground: warning.withValues(alpha: 0.16),
      title: displayTitle,
      subtitle: deadlineText,
    );
  }

  Widget _buildAgendaNoticeCard({
    required BuildContext context,
    required TimetableAgendaItem item,
    required IconData icon,
    required Color accentColor,
    required Color lightBackground,
    required Color darkBackground,
    required String title,
    required String subtitle,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (item.detailUrl.isNotEmpty) {
          context.push('/webview', extra: {
            'url': item.detailUrl,
            'title': item.title,
          });
        }
      },
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? darkBackground : lightBackground,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: accentColor.withValues(alpha: isDark ? 0.3 : 0.2),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 22,
              color: accentColor,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      height: 1.2,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.appColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayAgendaEntry {
  final int sortMinutes;
  final int priority;
  final int orderIndex;
  final Widget widget;

  const _DayAgendaEntry({
    required this.sortMinutes,
    required this.priority,
    required this.orderIndex,
    required this.widget,
  });
}
