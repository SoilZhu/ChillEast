import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../app/router/app_navigator.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../../core/widgets/login_required_placeholder.dart';
import '../../exam/models/exam_schedule_model.dart';
import '../../exam/providers/exam_provider.dart';
import '../../exam/services/exam_storage.dart';
import '../../timetable/models/course_model.dart';
import '../../timetable/utils/course_color_utils.dart';
import '../../timetable/utils/date_calculator.dart';
import '../../workspace/screens/webview_detail_screen.dart';

/// Displays today's (or tomorrow's after 22:00) courses and exams on the home feed.
class HomeTimetablePreviewSection extends ConsumerWidget {
  final bool isLoading;
  final bool isShowingTomorrow;
  final DateTime previewDate;
  final List<CourseModel> courses;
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
    required List<CourseModel> courses,
    required DateTime previewDate,
  }) {
    final authState = ref.watch(authStateProvider);
    if (authState.status == AuthStatus.unauthenticated &&
        !authState.hasAccount) {
      return true;
    }
    if (isLoading || courses.isNotEmpty) return true;

    final exams = ref.watch(examProvider).valueOrNull ?? [];
    return exams.any((e) =>
        !ExamStorage.isManualExamExpired(e) &&
        (e.isCurrentSemester() || e.isManual) &&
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
          Text(
            isShowingTomorrow
                ? context.l10n.tomorrowAgenda
                : context.l10n.todayAgenda,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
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

    // 当天考试日程（只显示本学期的考试）
    final examAsync = ref.watch(examProvider);
    final dayExams = examAsync.maybeWhen(
      data: (list) {
        final items = list
            .where((e) =>
                !ExamStorage.isManualExamExpired(e) &&
                (e.isCurrentSemester() || e.isManual) &&
                e.time != null &&
                e.time!.year == previewDate.year &&
                e.time!.month == previewDate.month &&
                e.time!.day == previewDate.day)
            .toList();
        items.sort(ExamScheduleModel.compareTime);
        return items;
      },
      orElse: () => <ExamScheduleModel>[],
    );

    if (!isLoading && courses.isEmpty && dayExams.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isShowingTomorrow
                  ? context.l10n.tomorrowAgenda
                  : context.l10n.todayAgenda,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            GestureDetector(
              onTap: onMoreTap,
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 22,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white54
                      : Colors.grey,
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
              for (int i = 0; i < dayExams.length; i++) ...[
                if (i > 0) const SizedBox(height: 4),
                HomeExamTaskCard(item: dayExams[i]),
              ],
              for (int i = 0; i < courses.length; i++) ...[
                if (i > 0 || dayExams.isNotEmpty) const SizedBox(height: 4),
                HomeCourseItemCard(course: courses[i]),
              ],
            ],
          ),
      ],
    );
  }
}

/// 考试卡片（红色底 + 考试时间与地点，严格显示第一个出现的时间）
class HomeExamTaskCard extends StatelessWidget {
  final ExamScheduleModel item;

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

    final showStatus = item.status.isNotEmpty &&
        item.status != '待考' &&
        item.status != context.l10n.examStatusPending;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (item.detailUrl.isNotEmpty) {
          AppNavigator.push(
            context,
            '/webview',
            extra: {
              'url': item.detailUrl,
              'title': item.title,
            },
            fallbackBuilder: (_) => WebViewDetailScreen(
              url: item.detailUrl,
              title: item.title,
            ),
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
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          displayTitle,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            height: 1.2,
                            color:
                                isDark ? Colors.white : const Color(0xFF2D3436),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (showStatus) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color:
                                const Color(0xFFE53935).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            item.status,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFE53935),
                            ),
                          ),
                        ),
                      ],
                    ],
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
  final CourseModel course;

  const HomeCourseItemCard({super.key, required this.course});

  @override
  Widget build(BuildContext context) {
    final baseColor = CourseColorUtils.getColorForCourse(course.name);
    final startTime =
        DateCalculator.getSectionTime(course.startPeriod)['start']!;
    final endTime = DateCalculator.getSectionTime(course.endPeriod)['end']!;

    final timeRange =
        '${startTime.hour.toString().padLeft(2, '0')}:${startTime.minute.toString().padLeft(2, '0')}-'
        '${endTime.hour.toString().padLeft(2, '0')}:${endTime.minute.toString().padLeft(2, '0')}';

    return Container(
      width: double.infinity,
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 16),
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
