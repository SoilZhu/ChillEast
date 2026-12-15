import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../models/course_reminder_rule.dart';
import '../services/course_reminder_storage.dart';
import '../utils/date_calculator.dart';
import '../utils/week_parser.dart';
import '../utils/course_color_utils.dart';
import 'course_detail_dialogs.dart';
import 'weekly_calendar_header_and_axis.dart';
import '../../../core/utils/l10n_extension.dart';

/// 周视图日历组件
class WeeklyCalendarView extends ConsumerStatefulWidget {
  final List<CourseModel> courses;
  final DateTime firstWeekMonday;
  final bool showEndTime;
  final VoidCallback? onCourseColorChanged;

  const WeeklyCalendarView({
    super.key,
    required this.courses,
    required this.firstWeekMonday,
    this.showEndTime = false,
    this.onCourseColorChanged,
  });

  @override
  WeeklyCalendarViewState createState() => WeeklyCalendarViewState();
}

class WeeklyCalendarViewState extends ConsumerState<WeeklyCalendarView> {
  late PageController _pageController;
  int _currentWeekNumber = 1;
  List<CourseReminderRule> _reminderRules = [];

  @override
  void initState() {
    super.initState();
    final initialWeek =
        DateCalculator.getCurrentWeekNumber(widget.firstWeekMonday);
    _currentWeekNumber = initialWeek.clamp(1, 20);
    _pageController = PageController(initialPage: _currentWeekNumber - 1);
    CourseColorUtils.syncCourses(widget.courses.map((c) => c.name));
    _loadReminderRules();
  }

  Future<void> _loadReminderRules() async {
    final rules = await ref.read(courseReminderStorageProvider).readRules();
    if (mounted) {
      setState(() {
        _reminderRules = rules;
      });
    }
  }

  void jumpToToday() {
    final nowWeek = DateCalculator.getCurrentWeekNumber(widget.firstWeekMonday);
    _pageController.animateToPage(
      nowWeek.clamp(1, 20) - 1,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didUpdateWidget(WeeklyCalendarView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.courses != widget.courses ||
        oldWidget.firstWeekMonday != widget.firstWeekMonday ||
        oldWidget.showEndTime != widget.showEndTime) {
      CourseColorUtils.syncCourses(widget.courses.map((c) => c.name));
      _loadReminderRules();
      setState(() {});
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.courses.isEmpty) {
      return Center(
        child: Text(
          context.l10n.noTimetableFound,
          style: TextStyle(
            fontSize: 14,
            color: Theme.of(context).hintColor.withValues(alpha: 0.5),
          ),
        ),
      );
    }

    return Column(
      children: [
        _buildWeekNavigation(_currentWeekNumber),
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: 20,
            onPageChanged: (page) {
              setState(() {
                _currentWeekNumber = page + 1;
              });
            },
            itemBuilder: (context, index) {
              final weekNum = index + 1;
              final monday =
                  DateCalculator.getWeekMonday(widget.firstWeekMonday, weekNum);
              return _buildTimetableGrid(monday, weekNum);
            },
          ),
        ),
      ],
    );
  }

  /// 构建周导航栏
  Widget _buildWeekNavigation(int weekNumber) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).appBarTheme.backgroundColor,
      ),
      child: Row(
        children: [
          const SizedBox(width: 8),
          Text(
            context.l10n.weekNumber(weekNumber),
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).brightness == Brightness.dark
                  ? Colors.white
                  : const Color(0xFF2D3436),
            ),
          ),
          const Spacer(),
        ],
      ),
    );
  }

  /// 构建课表网格
  Widget _buildTimetableGrid(DateTime weekMonday, int weekNumber) {
    final weekCourses = _getCoursesForWeek(weekNumber);

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = constraints.maxWidth;
        const double sectionHeight = 100.0;
        const double targetGap = 4.0;
        const int totalBigSections = 6;
        final double totalHeight =
            totalBigSections * (sectionHeight + targetGap) + 40.0;

        return SingleChildScrollView(
          scrollDirection: Axis.vertical,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: screenWidth,
              minHeight: totalHeight,
            ),
            child: Column(
              children: [
                WeeklyCalendarHeader(weekMonday: weekMonday),
                SizedBox(
                  height: totalHeight - 40,
                  width: screenWidth,
                  child: Stack(
                    children: [
                      WeeklyCalendarTimeAxis(
                        totalSections: totalBigSections,
                        height: sectionHeight,
                        gap: targetGap,
                        showEndTime: widget.showEndTime,
                      ),
                      ..._buildFixedCourseBlocks(weekCourses, screenWidth,
                          sectionHeight, targetGap, weekNumber),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 冲突层级排序规则：
  /// 1. 有教室的比没教室的层级更高（后绘制，置于上层）
  /// 2. 时长更短的比时长更长的层级更高（后绘制，置于上层）
  /// 3. 兜底按 startPeriod 和 id 稳定排序
  static int compareCourseLayers(CourseModel a, CourseModel b) {
    final aHasRoom = a.classroom.trim().isNotEmpty;
    final bHasRoom = b.classroom.trim().isNotEmpty;
    if (aHasRoom != bHasRoom) {
      return aHasRoom ? 1 : -1;
    }

    final aDuration = a.endPeriod - a.startPeriod + 1;
    final bDuration = b.endPeriod - b.startPeriod + 1;
    if (aDuration != bDuration) {
      return bDuration.compareTo(aDuration);
    }

    final startCompare = a.startPeriod.compareTo(b.startPeriod);
    if (startCompare != 0) return startCompare;
    return a.id.compareTo(b.id);
  }

  /// 判定两门课程是否存在时间重叠冲突（同一天且节次区间重叠）
  static bool areCoursesOverlapping(CourseModel a, CourseModel b) {
    if (a.dayOfWeek != b.dayOfWeek) return false;
    return a.startPeriod <= b.endPeriod && b.startPeriod <= a.endPeriod;
  }

  /// 构建固定的课程块
  List<Widget> _buildFixedCourseBlocks(
    List<CourseModel> courses,
    double screenWidth,
    double blockHeight,
    double gap,
    int weekNumber,
  ) {
    final blocks = <Widget>[];
    const timeColumnWidth = 55.0;
    final columnWidth = (screenWidth - timeColumnWidth) / 7.0;

    final sortedCourses = List<CourseModel>.from(courses)
      ..sort(compareCourseLayers);

    for (final course in sortedCourses) {
      final int bigSectionIndex = (course.startPeriod - 1) ~/ 2;
      final int periodDuration = (course.endPeriod - course.startPeriod + 1);
      final int bigSectionSpan = (periodDuration / 2).ceil();

      final top = bigSectionIndex * (blockHeight + gap);
      final height = bigSectionSpan * blockHeight + (bigSectionSpan - 1) * gap;

      final dayOffset = (course.dayOfWeek - 1) * columnWidth;
      final left = timeColumnWidth + dayOffset + (gap / 2);
      final width = columnWidth - gap;

      final conflicts = sortedCourses
          .where((other) => areCoursesOverlapping(course, other))
          .toList();
      final hasConflict = conflicts.length > 1;

      blocks.add(
        Positioned(
          top: top,
          left: left,
          width: width,
          height: height,
          child: WeeklyCourseBlock(
            course: course,
            weekNumber: weekNumber,
            reminderRules: _reminderRules,
            hasConflict: hasConflict,
            onTap: () => _showCourseDetail(
              course,
              weekNumber: weekNumber,
              conflictingCourses: conflicts,
            ),
          ),
        ),
      );
    }
    return blocks;
  }

  /// 显示课程详情
  void _showCourseDetail(
    CourseModel course, {
    required int weekNumber,
    List<CourseModel>? conflictingCourses,
  }) {
    final hasMultiple =
        conflictingCourses != null && conflictingCourses.length > 1;

    showDialog(
      context: context,
      builder: (dialogContext) {
        if (!hasMultiple) {
          return SingleCourseDetailDialog(
            course: course,
            weekNumber: weekNumber,
            onColorChanged: () {
              setState(() {});
              widget.onCourseColorChanged?.call();
            },
            onReminderChanged: _loadReminderRules,
          );
        }

        return ConflictingCoursesDialog(
          initialCourse: course,
          courses: conflictingCourses,
          weekNumber: weekNumber,
          onColorChanged: () {
            setState(() {});
            widget.onCourseColorChanged?.call();
          },
          onReminderChanged: _loadReminderRules,
        );
      },
    );
  }

  List<CourseModel> _getCoursesForWeek(int weekNumber) {
    return widget.courses.where((course) {
      final weeks = WeekParser.parseWeeks(course.weeks);
      return weeks.contains(weekNumber);
    }).toList();
  }
}
