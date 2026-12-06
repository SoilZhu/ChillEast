import 'package:flutter/material.dart';

import '../../features/home/models/home_feed_models.dart';
import '../../features/timetable/models/course_model.dart';
import '../../features/timetable/services/timetable_storage.dart';
import '../../features/timetable/utils/course_color_utils.dart';
import '../../features/timetable/utils/date_calculator.dart';
import '../../features/timetable/utils/ics_parser.dart';
import '../../features/timetable/utils/week_parser.dart';

/// Loads and formats today's (or tomorrow's after 22:00) upcoming timetable
/// preview for the home screen without coupling `features/home` to `features/timetable`.
class HomeTimetablePreviewLoader {
  const HomeTimetablePreviewLoader();

  Future<HomeTimetablePreviewData> load() async {
    final storage = TimetableStorage();
    if (!await storage.hasLocalTimetable()) {
      return const HomeTimetablePreviewData();
    }
    final icsContent = await storage.readTimetable();
    if (icsContent == null) {
      return const HomeTimetablePreviewData();
    }
    final allCourses = IcsParser.parse(icsContent);
    await CourseColorUtils.init();
    CourseColorUtils.syncCourses(allCourses.map((c) => c.name));
    final current = DateTime.now();
    final isAfter10PM = current.hour >= 22;
    final targetDate =
        isAfter10PM ? current.add(const Duration(days: 1)) : current;
    final dayOfWeek = targetDate.weekday;
    final firstWeekMonday = await storage.resolveFirstWeekMonday();
    final targetWeek =
        DateCalculator.getCurrentWeekNumber(firstWeekMonday, targetDate);

    final previewCourses = allCourses.where((course) {
      if (course.dayOfWeek != dayOfWeek) return false;
      if (targetWeek > 0) {
        return WeekParser.parseWeeks(course.weeks).contains(targetWeek);
      }
      return true;
    }).toList();

    final upcoming = <CourseModel>[];
    if (!isAfter10PM) {
      final currentMinutes = current.hour * 60 + current.minute;
      for (final course in previewCourses) {
        final end = DateCalculator.getSectionTime(course.endPeriod)['end'];
        if (end != null && end.hour * 60 + end.minute > currentMinutes) {
          upcoming.add(course);
        }
      }
    } else {
      upcoming.addAll(previewCourses);
    }
    upcoming.sort((a, b) => a.startPeriod.compareTo(b.startPeriod));

    return HomeTimetablePreviewData(
      courses: upcoming.map((c) {
        final start = DateCalculator.getSectionTime(c.startPeriod)['start'];
        final end = DateCalculator.getSectionTime(c.endPeriod)['end'];
        return HomeCourseItem(
          name: c.name,
          classroom: c.classroom,
          teacher: c.teacher,
          weeks: c.weeks,
          dayOfWeek: c.dayOfWeek,
          startPeriod: c.startPeriod,
          endPeriod: c.endPeriod,
          startTimeText: _formatTime(start),
          endTimeText: _formatTime(end),
          color: CourseColorUtils.getColorForCourse(c.name),
        );
      }).toList(),
      isShowingTomorrow: isAfter10PM,
      previewDate: DateTime(targetDate.year, targetDate.month, targetDate.day),
    );
  }

  static String _formatTime(TimeOfDay? t) => t == null
      ? ''
      : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}
