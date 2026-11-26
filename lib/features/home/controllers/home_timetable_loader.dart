import 'package:flutter/material.dart';
import '../../timetable/models/course_model.dart';
import '../../timetable/services/timetable_storage.dart';
import '../../timetable/utils/date_calculator.dart';
import '../../timetable/utils/ics_parser.dart';
import '../../timetable/utils/week_parser.dart';

/// Result produced by [HomeTimetableLoader.loadPreviewCourses].
class HomeTimetablePreviewResult {
  final List<CourseModel> courses;
  final bool? isShowingTomorrow;
  final DateTime? previewDate;

  const HomeTimetablePreviewResult({
    required this.courses,
    this.isShowingTomorrow,
    this.previewDate,
  });
}

/// Loads today's remaining courses (or tomorrow's full schedule after 22:00)
/// for the home timetable preview card.
class HomeTimetableLoader {
  const HomeTimetableLoader._();

  static Future<HomeTimetablePreviewResult> loadPreviewCourses({
    TimetableStorage? storage,
    DateTime? now,
  }) async {
    final timetableStorage = storage ?? TimetableStorage();
    final hasTimetable = await timetableStorage.hasLocalTimetable();
    if (!hasTimetable) {
      return const HomeTimetablePreviewResult(courses: []);
    }

    final icsContent = await timetableStorage.readTimetable();
    if (icsContent == null) {
      return const HomeTimetablePreviewResult(courses: []);
    }

    final allCourses = IcsParser.parse(icsContent);
    final current = now ?? DateTime.now();
    // 如果晚上10点以后，则显示明天的课表
    final bool isAfter10PM = current.hour >= 22;
    final targetDate =
        isAfter10PM ? current.add(const Duration(days: 1)) : current;

    final dayOfWeek = targetDate.weekday; // 1=周一, 7=周日
    final firstWeekMonday = await timetableStorage.resolveFirstWeekMonday();
    final targetWeek =
        DateCalculator.getCurrentWeekNumber(firstWeekMonday, targetDate);

    final previewCourses = allCourses.where((course) {
      if (course.dayOfWeek != dayOfWeek) return false;
      if (targetWeek > 0) {
        final courseWeeks = WeekParser.parseWeeks(course.weeks);
        return courseWeeks.contains(targetWeek);
      }
      return true;
    }).toList();

    // 只有在显示“今天”时，才根据当前时间过滤已结束的课
    final upcomingCourses = <CourseModel>[];
    if (!isAfter10PM) {
      final currentTime = TimeOfDay.fromDateTime(current);
      for (final course in previewCourses) {
        final endTime = DateCalculator.getSectionTime(course.endPeriod)['end'];
        if (endTime != null) {
          final endMinutes = endTime.hour * 60 + endTime.minute;
          final currentMinutes = currentTime.hour * 60 + currentTime.minute;
          if (endMinutes > currentMinutes) {
            upcomingCourses.add(course);
          }
        }
      }
    } else {
      // 明天的课表全量展示
      upcomingCourses.addAll(previewCourses);
    }

    upcomingCourses.sort((a, b) => a.startPeriod.compareTo(b.startPeriod));

    return HomeTimetablePreviewResult(
      courses: upcomingCourses,
      isShowingTomorrow: isAfter10PM,
      previewDate: DateTime(targetDate.year, targetDate.month, targetDate.day),
    );
  }
}
