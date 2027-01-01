import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../../core/widgets/login_required_placeholder.dart';
import '../models/home_feed_models.dart';
import '../providers/home_hooks.dart';

/// Displays today's (or tomorrow's after 22:00) courses and exams on the home feed.
class HomeTimetablePreviewSection extends ConsumerWidget {
  final bool isLoading;
  final bool isShowingTomorrow;
  final DateTime previewDate;
  final List<HomeCourseItem> courses;
  final VoidCallback onMoreTap;

  const HomeTimetablePreviewSection({
    super.key,
    required this.isLoading,
    required this.isShowingTomorrow,
    required this.previewDate,
    required this.courses,
    required this.onMoreTap,
  });

  /// Returns true when the timetable preview (or login placeholder) should render.
  static bool hasContent(
    WidgetRef ref, {
    required bool isLoading,
    required List<HomeCourseItem> courses,
    required DateTime previewDate,
  }) {
    final authState = ref.watch(authStateProvider);
    if (authState.status == AuthStatus.unauthenticated &&
        !authState.hasAccount) {
      return true;
    }
    if (isLoading || courses.isNotEmpty) return true;

    final exams = ref.watch(homeExamsProvider).valueOrNull ?? [];
    return exams.any((e) =>
        !e.isExpired &&
        e.isCurrentSemester &&
        e.time != null &&
        e.time!.year == previewDate.year &&
        e.time!.month == previewDate.month &&
        e.time!.day == previewDate.day);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authStateProvider);
    if (authState.status == AuthStatus.unauthenticated &&
        !authState.hasAccount) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.calendar_today_outlined,
                size: 16,
                color: context.appColors.textMuted,
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(
                child: Text(
                  isShowingTomorrow
                      ? context.l10n.tomorrowAgenda
                      : context.l10n.todayAgenda,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: context.appColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LoginRequiredPlaceholder(
            title: context.l10n.timetableLoginRequiredTitle,
            message: context.l10n.timetableLoginRequiredMessage,
            icon: Icons.calendar_today_outlined,
            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
          ),
        ],
      );
    }

    final examAsync = ref.watch(homeExamsProvider);
    final dayExams = examAsync.maybeWhen(
      data: (list) {
        final items = list
            .where((e) =>
                !e.isExpired &&
                e.isCurrentSemester &&
                e.time != null &&
                e.time!.year == previewDate.year &&
                e.time!.month == previewDate.month &&
                e.time!.day == previewDate.day)
            .toList();
        items.sort((a, b) {
          if (a.time == null && b.time == null) return 0;
          if (a.time == null) return 1;
          if (b.time == null) return -1;
          return a.time!.compareTo(b.time!);
        });
        return items;
      },
      orElse: () => <HomeExamItem>[],
    );

    final sortedEntries = _buildSortedEntries(dayExams, courses);

    if (!isLoading && sortedEntries.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 16,
                    color: context.appColors.textMuted,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Flexible(
                    child: Text(
                      isShowingTomorrow
                          ? context.l10n.tomorrowAgenda
                          : context.l10n.todayAgenda,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: context.appColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: onMoreTap,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xs),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: context.appColors.textMuted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (isLoading)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: CircularProgressIndicator(),
            ),
          )
        else
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int i = 0; i < sortedEntries.length; i++) ...[
                if (i > 0) const SizedBox(height: 4),
                sortedEntries[i].buildWidget(),
              ],
            ],
          ),
      ],
    );
  }

  /// Merges exams and courses for the preview day and sorts by start time
  /// (minutes since midnight), breaking ties with exam before course.
  /// Courses with out-of-range periods or unparseable start times sort last.
  static List<_PreviewAgendaEntry> _buildSortedEntries(
    List<HomeExamItem> exams,
    List<HomeCourseItem> courses,
  ) {
    final entries = <_PreviewAgendaEntry>[];
    for (int i = 0; i < exams.length; i++) {
      final exam = exams[i];
      final t = exam.time;
      final minutes = t != null ? t.hour * 60 + t.minute : _fallbackMinutes;
      entries.add(_PreviewAgendaEntry.exam(
        exam: exam,
        sortMinutes: minutes,
        orderIndex: i,
      ));
    }
    for (int i = 0; i < courses.length; i++) {
      final course = courses[i];
      entries.add(_PreviewAgendaEntry.course(
        course: course,
        sortMinutes: _parseCourseStartMinutes(course),
        orderIndex: i,
      ));
    }
    entries.sort((a, b) {
      final byTime = a.sortMinutes.compareTo(b.sortMinutes);
      if (byTime != 0) return byTime;
      final byPriority = a.priority.compareTo(b.priority);
      if (byPriority != 0) return byPriority;
      return a.orderIndex.compareTo(b.orderIndex);
    });
    return entries;
  }

  static const int _fallbackMinutes = 24 * 60;

  static int _parseCourseStartMinutes(HomeCourseItem course) {
    if (course.startPeriod < 1 || course.startPeriod > 12) {
      return _fallbackMinutes;
    }
    final parts = course.startTimeText.split(':');
    if (parts.length != 2) return _fallbackMinutes;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return _fallbackMinutes;
    return hour * 60 + minute;
  }
}

class _PreviewAgendaEntry {
  final int sortMinutes;
  final int priority;
  final int orderIndex;
  final HomeExamItem? exam;
  final HomeCourseItem? course;

  const _PreviewAgendaEntry._({
    required this.sortMinutes,
    required this.priority,
    required this.orderIndex,
    this.exam,
    this.course,
  });

  factory _PreviewAgendaEntry.exam({
    required HomeExamItem exam,
    required int sortMinutes,
    required int orderIndex,
  }) =>
      _PreviewAgendaEntry._(
        sortMinutes: sortMinutes,
        priority: 0,
        orderIndex: orderIndex,
        exam: exam,
      );

  factory _PreviewAgendaEntry.course({
    required HomeCourseItem course,
    required int sortMinutes,
    required int orderIndex,
  }) =>
      _PreviewAgendaEntry._(
        sortMinutes: sortMinutes,
        priority: 2,
        orderIndex: orderIndex,
        course: course,
      );

  Widget buildWidget() {
    if (exam != null) return HomeExamTaskCard(item: exam!);
    return HomeCourseItemCard(course: course!);
  }
}

/// 考试卡片（红色底 + 考试时间与地点，严格显示第一个出现的时间）
class HomeExamTaskCard extends StatelessWidget {
  final HomeExamItem item;

  const HomeExamTaskCard({super.key, required this.item});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final timeStr =
        item.time != null ? DateFormat('HH:mm').format(item.time!) : '';
    final location = item.location?.trim() ?? '';
    final timeLocation = location.isNotEmpty ? '$timeStr @ $location' : timeStr;

    final title = item.title.trim();
    final course = item.courseName.trim();
    final displayTitle = course.isNotEmpty
        ? (title.isNotEmpty && title != course ? '$course · $title' : course)
        : title;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (item.detailUrl.isNotEmpty) {
          context.push(
            '/webview',
            extra: {
              'url': item.detailUrl,
              'title': item.title,
            },
          );
        }
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF382326) : const Color(0xFFFFEBEE),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color:
                const Color(0xFFE53935).withValues(alpha: isDark ? 0.3 : 0.2),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.quiz_outlined,
              size: 22,
              color: Color(0xFFE53935),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayTitle,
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
                    timeLocation,
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.white70 : const Color(0xFF7F8C8D),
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

/// Course preview bar showing course name, time range, and classroom.
class HomeCourseItemCard extends StatelessWidget {
  final HomeCourseItem course;

  const HomeCourseItemCard({super.key, required this.course});

  @override
  Widget build(BuildContext context) {
    final timeRange = '${course.startTimeText}-${course.endTimeText}';

    return Container(
      width: double.infinity,
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: course.color,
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
              height: 1.2,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            [
              timeRange,
              course.classroom.trim(),
            ].where((s) => s.isNotEmpty).join(' @ '),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              height: 1.2,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
