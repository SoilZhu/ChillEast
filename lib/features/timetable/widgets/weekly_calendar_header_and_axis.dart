import 'package:flutter/material.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../models/course_reminder_rule.dart';
import '../services/course_reminder_storage.dart';
import '../utils/course_color_utils.dart';
import '../../../core/utils/l10n_extension.dart';

/// 周视图单个日期表头单元格
class WeeklyCalendarDayHeaderCell extends StatelessWidget {
  final DateTime date;
  final bool isToday;

  const WeeklyCalendarDayHeaderCell({
    super.key,
    required this.date,
    required this.isToday,
  });

  @override
  Widget build(BuildContext context) {
    final weekdays = [
      context.l10n.weekdayMon,
      context.l10n.weekdayTue,
      context.l10n.weekdayWed,
      context.l10n.weekdayThu,
      context.l10n.weekdayFri,
      context.l10n.weekdaySat,
      context.l10n.weekdaySun,
    ];

    return SizedBox(
      height: 60,
      child: ColoredBox(
        color: Theme.of(context).appBarTheme.backgroundColor ??
            Theme.of(context).scaffoldBackgroundColor,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              weekdays[date.weekday - 1],
              style: TextStyle(
                fontSize: 12,
                color: isToday
                    ? Theme.of(context).primaryColor
                    : Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: isToday ? FontWeight.bold : FontWeight.normal,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isToday
                    ? Theme.of(context).primaryColor
                    : Colors.transparent,
                shape: BoxShape.circle,
              ),
              child: Text(
                '${date.day}',
                style: TextStyle(
                  fontSize: 14,
                  color: isToday
                      ? Theme.of(context).colorScheme.onPrimary
                      : Theme.of(context).colorScheme.onSurface,
                  fontWeight: isToday ? FontWeight.bold : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 3天视图自定义滚动物理效果：
/// - 慢速滑动（|velocity| < velocityThreshold）按 1 天对齐
/// - 正常/快速滑动（|velocity| >= velocityThreshold）按 3 天步进，
///   起点随当前位置动态偏移，因此 1 天滑动会影响后续 3 天窗口。
class ThreeDayScrollPhysics extends ScrollPhysics {
  final double dayWidth;
  final double velocityThreshold;

  const ThreeDayScrollPhysics({
    required this.dayWidth,
    this.velocityThreshold = 400.0,
    super.parent,
  });

  @override
  ThreeDayScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return ThreeDayScrollPhysics(
      dayWidth: dayWidth,
      velocityThreshold: velocityThreshold,
      parent: buildParent(ancestor),
    );
  }

  /// 计算释放后的目标偏移量（公开以便单元测试）
  double computeTargetPixels(ScrollMetrics position, double velocity) {
    if (dayWidth <= 0) return position.pixels;
    final currentDay = position.pixels / dayWidth;
    final maxDay = (position.maxScrollExtent / dayWidth).round();

    int targetDay;
    if (velocity >= velocityThreshold) {
      targetDay = currentDay.floor() + 3;
    } else if (velocity <= -velocityThreshold) {
      targetDay = currentDay.ceil() - 3;
    } else {
      targetDay = currentDay.round();
    }

    targetDay = targetDay.clamp(0, maxDay < 0 ? 0 : maxDay);
    return targetDay * dayWidth;
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if ((velocity <= 0.0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0.0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }

    final Tolerance tolerance = toleranceFor(position);
    final double target = computeTargetPixels(position, velocity);
    if ((target - position.pixels).abs() < tolerance.distance &&
        velocity.abs() < tolerance.velocity) {
      return null;
    }

    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
}

/// 7天视图自定义滚动物理效果：按整周（7天，周一对齐）翻页吸附
class WeekScrollPhysics extends ScrollPhysics {
  final double dayWidth;
  final double velocityThreshold;

  const WeekScrollPhysics({
    required this.dayWidth,
    this.velocityThreshold = 300.0,
    super.parent,
  });

  @override
  WeekScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return WeekScrollPhysics(
      dayWidth: dayWidth,
      velocityThreshold: velocityThreshold,
      parent: buildParent(ancestor),
    );
  }

  double computeTargetPixels(ScrollMetrics position, double velocity) {
    final weekWidth = dayWidth * 7.0;
    if (weekWidth <= 0) return position.pixels;
    final currentWeek = position.pixels / weekWidth;
    final maxWeek = (position.maxScrollExtent / weekWidth).floor();

    int targetWeek;
    if (velocity >= velocityThreshold) {
      targetWeek = currentWeek.floor() + 1;
    } else if (velocity <= -velocityThreshold) {
      targetWeek = currentWeek.ceil() - 1;
    } else {
      targetWeek = currentWeek.round();
    }

    targetWeek = targetWeek.clamp(0, maxWeek < 0 ? 0 : maxWeek);
    return targetWeek * weekWidth;
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if ((velocity <= 0.0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0.0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }

    final Tolerance tolerance = toleranceFor(position);
    final double target = computeTargetPixels(position, velocity);
    if ((target - position.pixels).abs() < tolerance.distance &&
        velocity.abs() < tolerance.velocity) {
      return null;
    }

    return ScrollSpringSimulation(
      spring,
      position.pixels,
      target,
      velocity,
      tolerance: tolerance,
    );
  }

  @override
  bool get allowImplicitScrolling => false;
}

/// 周视图星期标题行
class WeeklyCalendarHeader extends StatelessWidget {
  final DateTime weekMonday;
  final int daysToShow;
  final bool showTimeAxisSpacer;

  const WeeklyCalendarHeader({
    super.key,
    required this.weekMonday,
    this.daysToShow = 7,
    this.showTimeAxisSpacer = true,
  });

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final todayStr = '${now.year}-${now.month}-${now.day}';

    return Container(
      height: 60,
      decoration: BoxDecoration(
        color: Theme.of(context).appBarTheme.backgroundColor,
      ),
      child: Row(
        children: [
          if (showTimeAxisSpacer) const SizedBox(width: 55),
          ...List.generate(daysToShow, (index) {
            final date = weekMonday.add(Duration(days: index));
            final isToday =
                '${date.year}-${date.month}-${date.day}' == todayStr;

            return Expanded(
              child: WeeklyCalendarDayHeaderCell(
                date: date,
                isToday: isToday,
              ),
            );
          }),
        ],
      ),
    );
  }
}

/// 周视图左侧大节时间轴
class WeeklyCalendarTimeAxis extends StatelessWidget {
  final int totalSections;
  final double height;
  final double gap;
  final bool showEndTime;

  const WeeklyCalendarTimeAxis({
    super.key,
    required this.totalSections,
    required this.height,
    required this.gap,
    required this.showEndTime,
  });

  static const _times = [
    ['08:00', '09:40'],
    ['10:05', '11:45'],
    ['14:30', '16:10'],
    ['16:35', '18:15'],
    ['19:30', '21:10'],
    ['21:20', '23:00'],
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(totalSections, (index) {
        return Container(
          height: height,
          width: 55,
          margin: EdgeInsets.only(bottom: gap),
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisAlignment: showEndTime
                ? MainAxisAlignment.spaceBetween
                : MainAxisAlignment.start,
            children: [
              Text(
                _times[index][0],
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.white54
                      : const Color(0xFF636E72),
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (showEndTime)
                Text(
                  _times[index][1],
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.white38
                        : const Color(0xFF9E9E9E),
                    fontWeight: FontWeight.w400,
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }
}

/// 周视图单个课程块卡片
class WeeklyCourseBlock extends StatelessWidget {
  final CourseModel course;
  final int weekNumber;
  final List<CourseReminderRule> reminderRules;
  final bool hasConflict;
  final VoidCallback onTap;

  const WeeklyCourseBlock({
    super.key,
    required this.course,
    required this.weekNumber,
    required this.reminderRules,
    required this.hasConflict,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = CourseColorUtils.getColorForCourse(course.name);
    final customRule = CourseReminderStorage.resolveEffectiveRule(
      rules: reminderRules,
      courseName: course.name,
      week: weekNumber,
      dayOfWeek: course.dayOfWeek,
      startPeriod: course.startPeriod,
    );

    final weekdays = [
      context.l10n.weekdayMon,
      context.l10n.weekdayTue,
      context.l10n.weekdayWed,
      context.l10n.weekdayThu,
      context.l10n.weekdayFri,
      context.l10n.weekdaySat,
      context.l10n.weekdaySun,
    ];
    final weekdayStr = weekdays[(course.dayOfWeek - 1).clamp(0, 6)];
    final semanticLabel = StringBuffer()
      ..write(
          '$weekdayStr 第${course.startPeriod}至${course.endPeriod}节，${course.name}')
      ..write(course.classroom.isNotEmpty ? '，教室：${course.classroom}' : '')
      ..write(hasConflict ? context.l10n.a11yCourseConflict : '');

    return Semantics(
      button: true,
      label: semanticLabel.toString(),
      hint: context.l10n.a11yTapForCourseDetail,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(6),
            border: hasConflict
                ? Border.all(
                    color: Colors.white.withValues(alpha: 0.4),
                    width: 1.0,
                  )
                : null,
            boxShadow: hasConflict
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 3,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Stack(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    course.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      height: 1.1,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  if (course.classroom.isNotEmpty)
                    Text(
                      course.classroom,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 9,
                        height: 1.1,
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
              if (customRule != null)
                Positioned(
                  top: 0,
                  right: 0,
                  child: Icon(
                    customRule.isDisabled
                        ? Icons.notifications_off_rounded
                        : Icons.alarm_on_rounded,
                    size: 11,
                    color: Colors.white.withValues(alpha: 0.9),
                  ),
                ),
              if (hasConflict)
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          context.l10n.courseConflictLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onPrimary
                                .withValues(alpha: 0.9),
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            height: 1.0,
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.layers_rounded,
                        size: 10,
                        color: Theme.of(context)
                            .colorScheme
                            .onPrimary
                            .withValues(alpha: 0.7),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
