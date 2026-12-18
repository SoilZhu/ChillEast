import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../models/course_reminder_rule.dart';
import '../services/course_reminder_storage.dart';
import '../utils/date_calculator.dart';
import '../utils/course_color_utils.dart';
import 'course_detail_dialogs.dart';
import 'weekly_calendar_header_and_axis.dart';
import '../../../core/utils/l10n_extension.dart';

/// 周视图日历组件（支持 7 天与 3 天模式平滑列宽缩放切换，左侧时间轴固定不动）
class WeeklyCalendarView extends ConsumerStatefulWidget {
  final List<CourseModel> courses;
  final DateTime firstWeekMonday;
  final bool showEndTime;
  final bool isThreeDayView;
  final VoidCallback? onCourseColorChanged;

  const WeeklyCalendarView({
    super.key,
    required this.courses,
    required this.firstWeekMonday,
    this.showEndTime = false,
    this.isThreeDayView = false,
    this.onCourseColorChanged,
  });

  @override
  WeeklyCalendarViewState createState() => WeeklyCalendarViewState();
}

class WeeklyCalendarViewState extends ConsumerState<WeeklyCalendarView>
    with SingleTickerProviderStateMixin {
  static const int _totalWeeks = 20;
  static const int _totalDays = _totalWeeks * 7;
  static const int _maxThreeDayStartIndex = _totalDays - 3;
  static const double _timeColumnWidth = 55.0;
  static const double _headerHeight = 60.0;
  static const double _sectionHeight = 100.0;
  static const double _targetGap = 4.0;
  static const int _totalBigSections = 6;

  late final AnimationController _widthAnimController;
  late final Animation<double> _widthCurve;
  double _fromVisibleDays = 7.0;
  double _toVisibleDays = 7.0;
  double _fromStartDay = 0.0;
  double _toStartDay = 0.0;
  bool _isAnimatingWidth = false;

  ScrollController? _stripController;
  int _currentWeekNumber = 1;
  int _currentStartDayIndex = 0;
  double _lastDayWidth = 0.0;
  List<CourseReminderRule> _reminderRules = [];

  DateTime get _normalizedFirstMonday {
    final d = widget.firstWeekMonday;
    final base = DateTime(d.year, d.month, d.day);
    return base.subtract(Duration(days: base.weekday - 1));
  }

  DateTime _dayDate(int dayIndex) {
    return _normalizedFirstMonday.add(Duration(days: dayIndex));
  }

  int _todayDayIndex() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = today.difference(_normalizedFirstMonday).inDays;
    return diff.clamp(0, _totalDays - 1);
  }

  double get _currentVisibleDays {
    if (!_isAnimatingWidth) return _toVisibleDays;
    return lerpDouble(_fromVisibleDays, _toVisibleDays, _widthCurve.value) ??
        _toVisibleDays;
  }

  double get _currentStartDay {
    if (!_isAnimatingWidth) return _currentStartDayIndex.toDouble();
    return lerpDouble(_fromStartDay, _toStartDay, _widthCurve.value) ??
        _toStartDay;
  }

  @override
  void initState() {
    super.initState();
    final initialWeek =
        DateCalculator.getCurrentWeekNumber(widget.firstWeekMonday)
            .clamp(1, _totalWeeks);
    _currentWeekNumber = initialWeek;
    _toVisibleDays = widget.isThreeDayView ? 3.0 : 7.0;
    _fromVisibleDays = _toVisibleDays;

    _currentStartDayIndex = widget.isThreeDayView
        ? _todayDayIndex().clamp(0, _maxThreeDayStartIndex)
        : (initialWeek - 1) * 7;
    _fromStartDay = _currentStartDayIndex.toDouble();
    _toStartDay = _fromStartDay;

    _widthAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      value: 1.0,
    );
    _widthCurve = CurvedAnimation(
      parent: _widthAnimController,
      curve: Curves.easeOutCubic,
    );
    _widthAnimController.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        _isAnimatingWidth = false;
        _resetStripController();
        setState(() {});
      }
    });

    CourseColorUtils.syncCourses(widget.courses.map((c) => c.name));
    _loadReminderRules();
  }

  void _resetStripController() {
    final old = _stripController;
    _stripController = null;
    _lastDayWidth = 0.0;
    old?.removeListener(_onStripScroll);
    old?.dispose();
  }

  void _ensureStripController(double dayWidth) {
    if (_stripController != null && (_lastDayWidth - dayWidth).abs() < 0.5) {
      return;
    }
    final old = _stripController;
    old?.removeListener(_onStripScroll);
    old?.dispose();
    _lastDayWidth = dayWidth;
    final controller = ScrollController(
      initialScrollOffset: _currentStartDayIndex * dayWidth,
    );
    controller.addListener(_onStripScroll);
    _stripController = controller;
  }

  void _onStripScroll() {
    if (!mounted || _isAnimatingWidth) return;
    final controller = _stripController;
    if (controller == null || !controller.hasClients || _lastDayWidth <= 0) {
      return;
    }
    final maxStart =
        widget.isThreeDayView ? _maxThreeDayStartIndex : _totalDays - 7;
    final newIndex = (controller.offset / _lastDayWidth)
        .round()
        .clamp(0, maxStart < 0 ? 0 : maxStart);
    if (newIndex != _currentStartDayIndex) {
      final newWeek = DateCalculator.getCurrentWeekNumber(
        widget.firstWeekMonday,
        _dayDate(newIndex),
      ).clamp(1, _totalWeeks);
      setState(() {
        _currentStartDayIndex = newIndex;
        _currentWeekNumber = newWeek;
      });
    }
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
    final targetDay = widget.isThreeDayView
        ? _todayDayIndex().clamp(0, _maxThreeDayStartIndex)
        : (DateCalculator.getCurrentWeekNumber(widget.firstWeekMonday)
                    .clamp(1, _totalWeeks) -
                1) *
            7;
    final targetWeek = DateCalculator.getCurrentWeekNumber(
      widget.firstWeekMonday,
      _dayDate(targetDay),
    ).clamp(1, _totalWeeks);

    if (_isAnimatingWidth) {
      setState(() {
        _toStartDay = targetDay.toDouble();
        _currentStartDayIndex = targetDay;
        _currentWeekNumber = targetWeek;
      });
      return;
    }

    final controller = _stripController;
    if (controller == null || !controller.hasClients || _lastDayWidth <= 0) {
      setState(() {
        _currentStartDayIndex = targetDay;
        _currentWeekNumber = targetWeek;
      });
      return;
    }

    final targetOffset = (targetDay * _lastDayWidth).clamp(
      controller.position.minScrollExtent,
      controller.position.maxScrollExtent,
    );
    controller.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didUpdateWidget(WeeklyCalendarView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isThreeDayView != widget.isThreeDayView) {
      final currentVis = _currentVisibleDays;
      final controller = _stripController;
      final currentStart = (!_isAnimatingWidth &&
              controller != null &&
              controller.hasClients &&
              _lastDayWidth > 0)
          ? controller.offset / _lastDayWidth
          : _currentStartDay;

      _fromVisibleDays = currentVis;
      _toVisibleDays = widget.isThreeDayView ? 3.0 : 7.0;
      _fromStartDay = currentStart;

      int targetStart;
      if (widget.isThreeDayView) {
        final nowWeek =
            DateCalculator.getCurrentWeekNumber(widget.firstWeekMonday)
                .clamp(1, _totalWeeks);
        targetStart = _currentWeekNumber == nowWeek
            ? _todayDayIndex().clamp(0, _maxThreeDayStartIndex)
            : ((_currentWeekNumber - 1) * 7).clamp(0, _maxThreeDayStartIndex);
      } else {
        final anchorWeek = DateCalculator.getCurrentWeekNumber(
          widget.firstWeekMonday,
          _dayDate(currentStart.round().clamp(0, _totalDays - 1)),
        ).clamp(1, _totalWeeks);
        targetStart = (anchorWeek - 1) * 7;
      }

      _toStartDay = targetStart.toDouble();
      _currentStartDayIndex = targetStart;
      _currentWeekNumber = DateCalculator.getCurrentWeekNumber(
        widget.firstWeekMonday,
        _dayDate(targetStart),
      ).clamp(1, _totalWeeks);

      _resetStripController();
      _isAnimatingWidth = true;
      _widthAnimController.forward(from: 0.0);
    }

    if (oldWidget.courses != widget.courses ||
        oldWidget.firstWeekMonday != widget.firstWeekMonday ||
        oldWidget.showEndTime != widget.showEndTime ||
        oldWidget.isThreeDayView != widget.isThreeDayView) {
      CourseColorUtils.syncCourses(widget.courses.map((c) => c.name));
      _loadReminderRules();
      setState(() {});
    }
  }

  @override
  void dispose() {
    _widthAnimController.dispose();
    _resetStripController();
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

    const double gridHeight =
        _totalBigSections * (_sectionHeight + _targetGap);
    const double totalHeight = _headerHeight + gridHeight;

    return Column(
      children: [
        _buildWeekNavigation(_currentWeekNumber),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final availableWidth =
                  (constraints.maxWidth - _timeColumnWidth)
                      .clamp(1.0, double.infinity);

              return SingleChildScrollView(
                scrollDirection: Axis.vertical,
                child: SizedBox(
                  height: totalHeight,
                  width: constraints.maxWidth,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 左侧固定时间轴（左右滑动及列宽动画时均保持不动）
                      SizedBox(
                        width: _timeColumnWidth,
                        child: Column(
                          children: [
                            Container(
                              height: _headerHeight,
                              color:
                                  Theme.of(context).appBarTheme.backgroundColor,
                            ),
                            WeeklyCalendarTimeAxis(
                              totalSections: _totalBigSections,
                              height: _sectionHeight,
                              gap: _targetGap,
                              showEndTime: widget.showEndTime,
                            ),
                          ],
                        ),
                      ),
                      // 右侧天列区域：动画期间用精确 Positioned 列渲染，避免 ScrollController 跳帧
                      Expanded(
                        child: _isAnimatingWidth
                            ? AnimatedBuilder(
                                animation: _widthCurve,
                                builder: (context, _) {
                                  return _buildAnimatedColumns(
                                    availableWidth,
                                    gridHeight,
                                  );
                                },
                              )
                            : _buildDayStrip(
                                availableWidth / _toVisibleDays,
                                gridHeight,
                              ),
                      ),
                    ],
                  ),
                ),
              );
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

  /// 动画过渡帧：按插值后的列宽与起始天同步绘制可见列，零跳帧
  Widget _buildAnimatedColumns(double availableWidth, double gridHeight) {
    final visDays = _currentVisibleDays;
    final dayWidth = availableWidth / visDays;
    final startDay = _currentStartDay;
    final firstIndex = startDay.floor().clamp(0, _totalDays - 1);
    final lastIndex = (startDay + visDays).ceil().clamp(0, _totalDays - 1);
    final now = DateTime.now();
    final todayStr = '${now.year}-${now.month}-${now.day}';

    return ClipRect(
      child: SizedBox(
        width: availableWidth,
        height: _headerHeight + gridHeight,
        child: Stack(
          children: [
            for (int dayIndex = firstIndex; dayIndex <= lastIndex; dayIndex++)
              Positioned(
                left: (dayIndex - startDay) * dayWidth,
                top: 0,
                width: dayWidth,
                height: _headerHeight + gridHeight,
                child: _buildDayColumn(dayIndex, dayWidth, gridHeight, todayStr),
              ),
          ],
        ),
      ),
    );
  }

  /// 静止状态：连续天列，7天模式按整周吸附，3天模式慢滑1天/快滑3天
  Widget _buildDayStrip(double dayWidth, double gridHeight) {
    _ensureStripController(dayWidth);
    final now = DateTime.now();
    final todayStr = '${now.year}-${now.month}-${now.day}';
    final ScrollPhysics physics = widget.isThreeDayView
        ? ThreeDayScrollPhysics(dayWidth: dayWidth)
        : WeekScrollPhysics(dayWidth: dayWidth);

    return ListView.builder(
      key: const ValueKey('calendar_day_strip'),
      controller: _stripController,
      scrollDirection: Axis.horizontal,
      itemExtent: dayWidth,
      itemCount: _totalDays,
      physics: physics,
      itemBuilder: (context, dayIndex) {
        return _buildDayColumn(dayIndex, dayWidth, gridHeight, todayStr);
      },
    );
  }

  /// 构建单个日期列（含日期表头 + 课程块）
  Widget _buildDayColumn(
    int dayIndex,
    double dayWidth,
    double gridHeight,
    String todayStr,
  ) {
    final date = _dayDate(dayIndex);
    final isToday = '${date.year}-${date.month}-${date.day}' == todayStr;
    final colWeek = DateCalculator.getCurrentWeekNumber(
      widget.firstWeekMonday,
      date,
    );
    final dayCourses = (colWeek >= 1 && colWeek <= _totalWeeks)
        ? (_getCoursesForWeek(colWeek)
            .where((c) => c.dayOfWeek == date.weekday)
            .toList()
          ..sort(compareCourseLayers))
        : const <CourseModel>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WeeklyCalendarDayHeaderCell(date: date, isToday: isToday),
        SizedBox(
          height: gridHeight,
          width: dayWidth,
          child: Stack(
            children: _buildDayCourseBlocks(
              dayCourses: dayCourses,
              columnWidth: dayWidth,
              weekNumber: colWeek,
            ),
          ),
        ),
      ],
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

  /// 构建单日列内的课程块
  List<Widget> _buildDayCourseBlocks({
    required List<CourseModel> dayCourses,
    required double columnWidth,
    required int weekNumber,
  }) {
    final blocks = <Widget>[];
    for (final course in dayCourses) {
      final int bigSectionIndex = (course.startPeriod - 1) ~/ 2;
      final int periodDuration = course.endPeriod - course.startPeriod + 1;
      final int bigSectionSpan = (periodDuration / 2).ceil();

      final top = bigSectionIndex * (_sectionHeight + _targetGap);
      final height =
          bigSectionSpan * _sectionHeight + (bigSectionSpan - 1) * _targetGap;

      final conflicts = dayCourses
          .where((other) => areCoursesOverlapping(course, other))
          .toList();

      blocks.add(
        Positioned(
          top: top,
          left: _targetGap / 2,
          width: (columnWidth - _targetGap).clamp(1.0, double.infinity),
          height: height,
          child: WeeklyCourseBlock(
            course: course,
            weekNumber: weekNumber,
            reminderRules: _reminderRules,
            hasConflict: conflicts.length > 1,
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
