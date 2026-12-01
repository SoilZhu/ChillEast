import '../models/course_model.dart';

/// Pure-Dart parser for YDJWXT (移动教务系统) timetable JSON payloads.
class YdjwxtJsonParser {
  /// 从 JSON 中提取第一周周一的日期
  static DateTime? extractFirstWeekMonday(
    Map<String, dynamic> json, {
    void Function(Object error)? onError,
  }) {
    try {
      final data = json['data'];
      if (data == null || data is! List || data.isEmpty) return null;

      final dateList = data[0]['date'];
      if (dateList == null || dateList is! List || dateList.isEmpty) return null;

      // 找到星期一 (xqid == "1")
      final mondayInfo = dateList.cast<dynamic>().firstWhere(
        (d) => d is Map && d['xqid']?.toString() == '1',
        orElse: () => dateList.first,
      );

      final mxrq = mondayInfo['mxrq']?.toString();
      final zc = int.tryParse(mondayInfo['zc']?.toString() ?? '');

      if (mxrq != null && zc != null) {
        final date = DateTime.parse(mxrq);
        // 计算第一周周一：当前周一日期 - (当前周次 - 1) * 7天
        return date.subtract(Duration(days: (zc - 1) * 7));
      }
    } catch (e) {
      onError?.call(e);
    }
    return null;
  }

  /// 解析单周的 JSON 数据
  static List<CourseModel> parseWeekJson(
    Map<String, dynamic> json, {
    void Function(Object error)? onError,
  }) {
    final courses = <CourseModel>[];

    try {
      final data = json['data'];
      if (data == null || data is! List || data.isEmpty) {
        return courses;
      }

      final coursesList = data[0]['courses'];
      if (coursesList == null || coursesList is! List) {
        return courses;
      }

      for (final item in coursesList) {
        final courseName = item['courseName']?.toString() ?? '';
        if (courseName.isEmpty) continue;

        final teacher = item['teacherName']?.toString() ?? '';
        final classroom = item['classroomName']?.toString() ?? '';
        final dayOfWeek = int.tryParse(item['weekDay']?.toString() ?? '') ?? 0;

        // 解析节次 (例如 "10304" -> Day 1, 03-04节; "609101112" -> Day 6, 09-12节)
        final classTime = item['classTime']?.toString() ?? '';
        var startPeriod = 0;
        var endPeriod = 0;
        var periods = '';

        if (classTime.length >= 3) {
          startPeriod = int.tryParse(classTime.substring(1, 3)) ?? 0;
          endPeriod =
              int.tryParse(classTime.substring(classTime.length - 2)) ??
              startPeriod;
        }

        // 备选/校准方案：weekNoteDetail (例如 "103,104", "609,610,611,612")
        if (startPeriod == 0 || endPeriod == 0) {
          final weekNoteDetail = item['weekNoteDetail']?.toString() ?? '';
          final parts = weekNoteDetail
              .split(',')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList();
          if (parts.isNotEmpty) {
            startPeriod =
                int.tryParse(
                  parts.first.length > 2
                      ? parts.first.substring(parts.first.length - 2)
                      : parts.first,
                ) ??
                0;
            endPeriod =
                int.tryParse(
                  parts.last.length > 2
                      ? parts.last.substring(parts.last.length - 2)
                      : parts.last,
                ) ??
                startPeriod;
          }
        }

        // 兜底方案：如果存在 coursesNote (例如 4 节连上)
        final coursesNote =
            int.tryParse(item['coursesNote']?.toString() ?? '') ?? 0;
        if (startPeriod > 0 &&
            coursesNote > 0 &&
            endPeriod < startPeriod + coursesNote - 1) {
          endPeriod = startPeriod + coursesNote - 1;
        }

        if (startPeriod > 0 && endPeriod > 0) {
          periods =
              '${startPeriod.toString().padLeft(2, '0')}-${endPeriod.toString().padLeft(2, '0')}';
        }

        final weeksStr = item['classWeek']?.toString() ?? '';
        final id =
            item['jx0408id']?.toString() ??
            '${courseName}_${dayOfWeek}_$startPeriod';

        courses.add(
          CourseModel(
            id: id,
            name: courseName,
            teacher: teacher,
            classroom: classroom,
            weeks: weeksStr.contains('(周)') ? weeksStr : '$weeksStr(周)',
            periods: periods,
            dayOfWeek: dayOfWeek == 0 ? 7 : dayOfWeek,
            startPeriod: startPeriod,
            endPeriod: endPeriod,
          ),
        );
      }
    } catch (e) {
      onError?.call(e);
    }

    return courses;
  }

  /// 合并 20 周的数据并去重
  static List<CourseModel> mergeWeeks(List<List<CourseModel>> allWeeksData) {
    // 使用唯一的课程标识作为 Key
    // 标识：课程名 + 老师 + 教室 + 星期 + 节次
    final mergedMap = <String, CourseModel>{};

    for (final weekCourses in allWeeksData) {
      for (final course in weekCourses) {
        final key =
            '${course.name}_${course.teacher}_${course.dayOfWeek}_${course.periods}_${course.classroom}';

        if (!mergedMap.containsKey(key)) {
          mergedMap[key] = course;
        }
      }
    }

    return mergedMap.values.toList();
  }
}
