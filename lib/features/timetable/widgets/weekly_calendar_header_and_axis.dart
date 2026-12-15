import 'package:flutter/material.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../models/course_reminder_rule.dart';
import '../services/course_reminder_storage.dart';
import '../utils/course_color_utils.dart';
import '../../../core/utils/l10n_extension.dart';

/// 周视图星期标题行
class WeeklyCalendarHeader extends StatelessWidget {
  final DateTime weekMonday;

  const WeeklyCalendarHeader({
    super.key,
    required this.weekMonday,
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
    final now = DateTime.now();
    final todayStr = '${now.year}-${now.month}-${now.day}';

    return Container(
      height: 60,
      decoration: BoxDecoration(
        color: Theme.of(context).appBarTheme.backgroundColor,
      ),
      child: Row(
        children: [
          const SizedBox(width: 55),
          ...List.generate(7, (index) {
            final date = weekMonday.add(Duration(days: index));
            final isToday =
                '${date.year}-${date.month}-${date.day}' == todayStr;

            return Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    weekdays[index],
                    style: TextStyle(
                      fontSize: 12,
                      color: isToday
                          ? Theme.of(context).primaryColor
                          : (Theme.of(context).brightness == Brightness.dark
                              ? Colors.white60
                              : const Color(0xFF636E72)),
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
                            ? Colors.white
                            : (Theme.of(context).brightness == Brightness.dark
                                ? Colors.white
                                : const Color(0xFF2D3436)),
                        fontWeight: isToday ? FontWeight.bold : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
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
                const Positioned(
                  bottom: 0,
                  right: 0,
                  child: Icon(
                    Icons.layers_rounded,
                    size: 10,
                    color: Colors.white70,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
