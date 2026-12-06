import '../../core/services/live_scheduler.dart';
import '../../features/library/services/library_storage.dart';
import '../../features/timetable/models/course_model.dart';
import '../../features/timetable/services/timetable_storage.dart';
import '../../features/timetable/utils/date_calculator.dart';
import '../../features/timetable/utils/week_parser.dart';

/// Feature-backed window collector for [LiveScheduler].
Future<List<LiveWindow>> collectLiveWindows(
  DateTime now,
  int reminderMin,
  int libMin,
) async {
  final windows = <LiveWindow>[];
  final horizon = now.add(const Duration(days: 7));
  final past = now.subtract(const Duration(hours: 3));

  if (reminderMin > 0) {
    try {
      final storage = TimetableStorage();
      if (await storage.hasLocalTimetable()) {
        final courses = await storage.readCourseList();
        final meta = await storage.readMetadata();
        final firstMondayStr = meta?['firstWeekMonday'] as String?;
        if (courses.isNotEmpty && firstMondayStr != null) {
          final firstMonday = DateTime.parse(firstMondayStr);
          for (final c in courses) {
            windows.addAll(_courseWindows(
              c,
              firstMonday,
              reminderMin,
              now,
              horizon,
              past,
            ));
          }
        }
      }
    } catch (_) {}
  }

  if (libMin > 0) {
    try {
      final l10n = await LiveScheduler().getL10n();
      final reserves = await LibraryStorage.getCachedReserves();
      for (final r in reserves) {
        final start = r.startTime;
        final ws = start.subtract(Duration(minutes: libMin));
        if (start.isBefore(past) || ws.isAfter(horizon)) continue;
        final id = 82000000 +
            ((r.id.hashCode ^ start.millisecondsSinceEpoch) & 0x7fffffff) %
                1000000;
        windows.add(LiveWindow(
          id: id,
          kind: 'library',
          name: l10n.seatWithNumber(r.seatNum),
          location: r.fullRoomName,
          start: start,
          leadMin: libMin,
        ));
      }
    } catch (_) {}
  }
  return windows;
}

List<LiveWindow> _courseWindows(
  CourseModel c,
  DateTime firstMonday,
  int leadMin,
  DateTime now,
  DateTime horizon,
  DateTime past,
) {
  final out = <LiveWindow>[];
  late final List<int> weeks;
  try {
    weeks = WeekParser.parseWeeks(c.weeks).toList();
  } catch (_) {
    return out;
  }
  for (final weekNum in weeks) {
    DateTime date;
    try {
      date = DateCalculator.calculateDate(
        firstWeekMonday: firstMonday,
        weekNumber: weekNum,
        dayOfWeek: c.dayOfWeek,
      );
    } catch (_) {
      continue;
    }
    Map<String, dynamic> timeMap;
    try {
      timeMap = DateCalculator.getSectionTime(c.startPeriod);
    } catch (_) {
      continue;
    }
    final tod = timeMap['start'];
    final start = DateTime(
      date.year,
      date.month,
      date.day,
      (tod.hour as int),
      (tod.minute as int),
    );
    final ws = start.subtract(Duration(minutes: leadMin));
    if (start.isBefore(past) || ws.isAfter(horizon)) continue;
    final id = 81000000 +
        ((c.id.hashCode ^ start.millisecondsSinceEpoch) & 0x7fffffff) %
            1000000;
    out.add(LiveWindow(
      id: id,
      kind: 'course',
      name: c.name,
      location: c.classroom,
      start: start,
      leadMin: leadMin,
    ));
  }
  return out;
}
