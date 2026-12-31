import 'package:flutter/material.dart';
import '../../core/services/home_widget_service.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../../features/exam/services/exam_storage.dart';
import '../../features/homework/services/homework_storage.dart';
import '../../features/timetable/services/timetable_storage.dart';
import '../../features/timetable/utils/course_color_utils.dart';
import '../../features/timetable/utils/date_calculator.dart';
import '../../features/timetable/utils/ics_parser.dart';
import '../../features/timetable/utils/week_parser.dart';
import '../../l10n/app_localizations.dart';

/// Feature-backed agenda builder for [HomeWidgetService].
class HomeWidgetAgendaBuilder {
  /// 按星期与周次筛选当天课程（week <= 0 时不过滤周次），按开始节排序。
  static List<CourseModel> filterDayCourses(
    List<CourseModel> all,
    int dayOfWeek,
    int week,
  ) {
    final result = all.where((course) {
      if (course.dayOfWeek != dayOfWeek) return false;
      if (week > 0) {
        return WeekParser.parseWeeks(course.weeks).contains(week);
      }
      return true;
    }).toList()
      ..sort((a, b) => a.startPeriod.compareTo(b.startPeriod));
    return result;
  }

  /// 筛选截止于预览日期的待办作业，按截止时间排序。
  static List<HomeworkModel> filterDayHomework(
    List<HomeworkModel> all,
    DateTime previewDate,
  ) {
    final result = all.where((h) {
      if (h.status != HomeworkStatus.pending) return false;
      final end = h.endTime;
      if (end == null) return false;
      return end.year == previewDate.year &&
          end.month == previewDate.month &&
          end.day == previewDate.day;
    }).toList()
      ..sort((a, b) => a.endTime!.compareTo(b.endTime!));
    return result;
  }

  /// 仅保留今天 22 点前未结束的课程（预览明天时不过滤）。
  static List<CourseModel> filterFinishedCourses(
    List<CourseModel> courses,
    TimeOfDay now,
  ) {
    final currentMinutes = now.hour * 60 + now.minute;
    return courses.where((course) {
      final end = DateCalculator.getSectionTime(course.endPeriod)['end'];
      if (end == null) return true;
      return (end.hour * 60 + end.minute) > currentMinutes;
    }).toList();
  }

  /// 稳定字符串哈希（djb2），避免 Dart String.hashCode 跨运行不一致。
  static int stableHash(String input) {
    var hash = 5381;
    for (final rune in input.runes) {
      hash = ((hash << 5) + hash + rune) & 0xFFFFFFFF;
    }
    return hash;
  }

  /// 与课表日程页同色：直接委托 [CourseColorUtils]，避免两端配色分叉。
  static int courseColorFor(String courseName) {
    return CourseColorUtils.getColorForCourse(courseName).toARGB32();
  }

  static String courseTimeRange(CourseModel course) {
    String two(int v) => v.toString().padLeft(2, '0');
    final start = DateCalculator.getSectionTime(course.startPeriod)['start']!;
    final end = DateCalculator.getSectionTime(course.endPeriod)['end']!;
    return '${two(start.hour)}:${two(start.minute)}-'
        '${two(end.hour)}:${two(end.minute)}';
  }

  /// 筛选预览日期的未过期本学期（或手动添加）考试，按开始时间升序排序。
  static List<ExamScheduleModel> filterDayExams(
    List<ExamScheduleModel> all,
    DateTime previewDate, {
    DateTime? firstWeekMonday,
    DateTime? referenceTime,
  }) {
    final ref = referenceTime ?? DateTime.now();
    final result = all.where((e) {
      if (ExamStorage.isExamExpired(e, ref)) return false;
      final isCurrent = e.isCurrentSemester(
            firstWeekMonday: firstWeekMonday,
            referenceTime: ref,
          ) ||
          e.isManual;
      if (!isCurrent) return false;
      final t = e.time;
      if (t == null) return false;
      return t.year == previewDate.year &&
          t.month == previewDate.month &&
          t.day == previewDate.day;
    }).toList()
      ..sort((a, b) => a.time!.compareTo(b.time!));
    return result;
  }

  /// 组装日程数据（按开始/截止时间升序混排，同刻优先级：考试 > 作业 > 课程；
  /// 异常节次课程兜底排最后，[maxItems] 仅作兜底上限，避免极端数据撑爆小组件）。
  static Map<String, dynamic> buildAgendaMap({
    required String title,
    required String dateLine,
    required bool isTomorrow,
    required String emptyText,
    required List<HomeworkModel> dayHomework,
    required List<CourseModel> dayCourses,
    List<ExamScheduleModel> dayExams = const [],
    required String deadlinePrefix,
    required String noDeadline,
    DateTime? targetDate,
    int maxItems = 20,
  }) {
    const fallbackMinutes = 24 * 60;
    final entries = <({
      int sortMinutes,
      int priority,
      int orderIndex,
      Map<String, dynamic> item,
    })>[];

    for (int i = 0; i < dayExams.length; i++) {
      final e = dayExams[i];
      final t = e.time;
      final timeStr = t != null
          ? '${t.hour.toString().padLeft(2, '0')}:'
              '${t.minute.toString().padLeft(2, '0')}'
          : '';
      final rawTitle = e.title.trim();
      final course = e.courseName.trim();
      final displayTitle = course.isNotEmpty
          ? (rawTitle.isNotEmpty && rawTitle != course
              ? '$course · $rawTitle'
              : course)
          : rawTitle;
      entries.add((
        sortMinutes: t != null ? t.hour * 60 + t.minute : fallbackMinutes,
        priority: 0,
        orderIndex: i,
        item: {
          'kind': 'exam',
          'title': displayTitle,
          'room': e.location?.trim() ?? '',
          'sub': timeStr,
          'color': HomeWidgetService.examAccent,
          'endTimeMs': t?.millisecondsSinceEpoch ?? 0,
        },
      ));
    }

    for (int i = 0; i < dayHomework.length; i++) {
      final h = dayHomework[i];
      final end = h.endTime;
      final time = end != null
          ? '${end.hour.toString().padLeft(2, '0')}:'
              '${end.minute.toString().padLeft(2, '0')}'
          : noDeadline;
      final course = h.courseName.trim();
      entries.add((
        sortMinutes: end != null ? end.hour * 60 + end.minute : fallbackMinutes,
        priority: 1,
        orderIndex: i,
        item: {
          'kind': 'homework',
          'title': h.title,
          'sub': course.isEmpty
              ? '$deadlinePrefix $time'
              : '$course · $deadlinePrefix $time',
          'room': '',
          'color': HomeWidgetService.homeworkAccent,
          'endTimeMs': end?.millisecondsSinceEpoch ?? 0,
        },
      ));
    }

    for (int i = 0; i < dayCourses.length; i++) {
      final c = dayCourses[i];
      // 小组件三行样式：标题课程名 / `@教室` / 副文本`时间段, 老师`
      final room = c.classroom.trim();
      final teacher = c.teacher.trim();
      final sub = [
        courseTimeRange(c),
        teacher,
      ].where((s) => s.isNotEmpty).join(', ');
      int sortMinutes = fallbackMinutes;
      if (c.startPeriod >= 1 && c.startPeriod <= 12) {
        final startSection = DateCalculator.getSectionTime(c.startPeriod)['start'];
        if (startSection != null) {
          sortMinutes = startSection.hour * 60 + startSection.minute;
        }
      }
      int endTimeMs = 0;
      if (targetDate != null) {
        final endSection = DateCalculator.getSectionTime(c.endPeriod)['end'];
        if (endSection != null) {
          final endDt = DateTime(
            targetDate.year,
            targetDate.month,
            targetDate.day,
            endSection.hour,
            endSection.minute,
          );
          endTimeMs = endDt.millisecondsSinceEpoch;
        }
      }
      entries.add((
        sortMinutes: sortMinutes,
        priority: 2,
        orderIndex: i,
        item: {
          'kind': 'course',
          'title': c.name,
          'room': room,
          'sub': sub,
          'color': courseColorFor(c.name),
          'endTimeMs': endTimeMs,
        },
      ));
    }

    entries.sort((a, b) {
      final byTime = a.sortMinutes.compareTo(b.sortMinutes);
      if (byTime != 0) return byTime;
      final byPriority = a.priority.compareTo(b.priority);
      if (byPriority != 0) return byPriority;
      return a.orderIndex.compareTo(b.orderIndex);
    });

    final items = entries.take(maxItems).map((e) => e.item).toList();
    return {
      'title': title,
      'dateLine': dateLine,
      'isTomorrow': isTomorrow,
      'emptyText': emptyText,
      'items': items,
    };
  }

  /// 从 TimetableStorage / HomeworkStorage 计算当前应展示的日程及未来 7 天日程。
  static Future<Map<String, dynamic>> buildAgendaData(AppLocalizations l10n) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = HomeWidgetService.previewDateFor(now);
    final isTomorrow = HomeWidgetService.isTomorrowPreview(now);

    List<CourseModel> allCourses = [];
    DateTime? firstWeekMonday;
    try {
      final storage = TimetableStorage();
      if (await storage.hasLocalTimetable()) {
        final icsContent = await storage.readTimetable();
        if (icsContent != null) {
          allCourses = IcsParser.parse(icsContent);
          try {
            firstWeekMonday = await storage.resolveFirstWeekMonday();
          } catch (_) {}
        }
      }
    } catch (_) {}

    await CourseColorUtils.init();
    CourseColorUtils.syncCourses(allCourses.map((c) => c.name));

    List<HomeworkModel> allHomework = [];
    try {
      allHomework = await HomeworkStorage().readHomeworkList();
    } catch (_) {}

    List<ExamScheduleModel> allExams = [];
    try {
      allExams = await ExamStorage().readExamList();
    } catch (_) {}

    // 1. 单日传统数据（供老逻辑及顶层字段兼容）
    int currentWeek = 0;
    if (firstWeekMonday != null) {
      try {
        currentWeek =
            DateCalculator.getCurrentWeekNumber(firstWeekMonday, target);
      } catch (_) {}
    }
    var dayCourses = filterDayCourses(allCourses, target.weekday, currentWeek);
    if (!isTomorrow) {
      dayCourses =
          filterFinishedCourses(dayCourses, TimeOfDay.fromDateTime(now));
    }
    final dayHomework = filterDayHomework(allHomework, target);
    final dayExams = filterDayExams(
      allExams,
      target,
      firstWeekMonday: firstWeekMonday,
      referenceTime: now,
    );

    final weekdayStr = HomeWidgetService.weekdayName(l10n, target.weekday);
    final singleDateLine = currentWeek > 0
        ? '${l10n.weekNumber(currentWeek)} $weekdayStr'
        : '${target.month}月${target.day}日 $weekdayStr';
    final singleMap = buildAgendaMap(
      title: isTomorrow ? l10n.tomorrowAgenda : l10n.todayAgenda,
      dateLine: singleDateLine,
      isTomorrow: isTomorrow,
      emptyText: isTomorrow ? l10n.noCoursesTomorrow : l10n.noCoursesToday,
      dayHomework: dayHomework,
      dayCourses: dayCourses,
      dayExams: dayExams,
      deadlinePrefix: l10n.deadlinePrefix,
      noDeadline: l10n.noDeadline,
      targetDate: target,
    );

    // 2. 多日结构（未来 7 天全量待办、考试与课程，附带 endTimeMs）
    String two(int v) => v.toString().padLeft(2, '0');
    final days = <Map<String, dynamic>>[];

    for (int i = 0; i < 7; i++) {
      final dayDate = today.add(Duration(days: i));
      int w = 0;
      if (firstWeekMonday != null) {
        try {
          w = DateCalculator.getCurrentWeekNumber(firstWeekMonday, dayDate);
        } catch (_) {}
      }
      final coursesForDay = filterDayCourses(allCourses, dayDate.weekday, w);
      final homeworkForDay = filterDayHomework(allHomework, dayDate);
      final examsForDay = filterDayExams(
        allExams,
        dayDate,
        firstWeekMonday: firstWeekMonday,
        referenceTime: now,
      );
      final wdStr = HomeWidgetService.weekdayName(l10n, dayDate.weekday);
      final dl = w > 0
          ? '${l10n.weekNumber(w)} $wdStr'
          : '${dayDate.month}月${dayDate.day}日 $wdStr';
      final dateStr =
          '${dayDate.year}-${two(dayDate.month)}-${two(dayDate.day)}';

      final dayMap = buildAgendaMap(
        title: '',
        dateLine: dl,
        isTomorrow: false,
        emptyText: '',
        dayHomework: homeworkForDay,
        dayCourses: coursesForDay,
        dayExams: examsForDay,
        deadlinePrefix: l10n.deadlinePrefix,
        noDeadline: l10n.noDeadline,
        targetDate: dayDate,
      );

      days.add({
        'date': dateStr,
        'dateLine': dl,
        'items': dayMap['items'],
      });
    }

    // 3. 提取所有关键时间节点闹钟
    final alarms = HomeWidgetService.extractAlarmTimestamps(now: now, days: days);

    return {
      ...singleMap,
      'todayTitle': l10n.todayAgenda,
      'tomorrowTitle': l10n.tomorrowAgenda,
      'todayEmptyText': l10n.noCoursesToday,
      'tomorrowEmptyText': l10n.noCoursesTomorrow,
      'days': days,
      'alarms': alarms,
    };
  }

  /// 组装 4x4 周视图小组件的本周课表数据。
  static Map<String, dynamic> buildWeekMap({
    required String title,
    required String weekBadge,
    required int todayWeekday,
    required List<CourseModel> weekCourses,
  }) {
    final courses = weekCourses
        .map((c) => {
              'dayOfWeek': c.dayOfWeek,
              'startPeriod': c.startPeriod,
              'endPeriod': c.endPeriod,
              'name': c.name,
              'room': c.classroom.trim(),
              'color': courseColorFor(c.name),
            })
        .toList();
    return {
      'title': title,
      'weekBadge': weekBadge,
      'todayWeekday': todayWeekday,
      'courses': courses,
    };
  }

  /// 从 TimetableStorage 读取本周全部课程，供 4x4 周视图小组件展示。
  static Future<Map<String, dynamic>> buildWeekData(
      AppLocalizations l10n) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    List<CourseModel> allCourses = [];
    DateTime? firstWeekMonday;
    try {
      final storage = TimetableStorage();
      if (await storage.hasLocalTimetable()) {
        final icsContent = await storage.readTimetable();
        if (icsContent != null) {
          allCourses = IcsParser.parse(icsContent);
          try {
            firstWeekMonday = await storage.resolveFirstWeekMonday();
          } catch (_) {}
        }
      }
    } catch (_) {}

    await CourseColorUtils.init();
    CourseColorUtils.syncCourses(allCourses.map((c) => c.name));

    int currentWeek = 0;
    if (firstWeekMonday != null) {
      try {
        currentWeek =
            DateCalculator.getCurrentWeekNumber(firstWeekMonday, today);
      } catch (_) {}
    }

    final weekCourses = <CourseModel>[];
    for (int day = 1; day <= 7; day++) {
      weekCourses.addAll(filterDayCourses(allCourses, day, currentWeek));
    }

    return buildWeekMap(
      title: l10n.tabTimetable,
      weekBadge: currentWeek > 0 ? l10n.weekNumber(currentWeek) : '',
      todayWeekday: today.weekday,
      weekCourses: weekCourses,
    );
  }
}
