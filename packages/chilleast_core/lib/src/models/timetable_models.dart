import 'course_model.dart';

/// Result of fetching and merging a full semester timetable from YDJWXT.
class TimetableFetchResult {
  const TimetableFetchResult({
    required this.courses,
    this.firstWeekMonday,
    this.weeksFetched = 0,
  });

  final List<CourseModel> courses;
  final DateTime? firstWeekMonday;
  final int weeksFetched;
}

/// Summary result of a timetable sync operation.
class TimetableSyncResult {
  const TimetableSyncResult({
    required this.success,
    this.courseCount = 0,
    this.message,
  });

  final bool success;
  final int courseCount;
  final String? message;
}
