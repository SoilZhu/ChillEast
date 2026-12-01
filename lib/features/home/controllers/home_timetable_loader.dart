import '../models/home_feed_models.dart';

/// Result produced by [HomeTimetableLoader.loadPreviewCourses].
typedef HomeTimetablePreviewResult = HomeTimetablePreviewData;

/// Helper delegating home timetable preview loading to an injected loader
/// callback so `features/home` does not import `features/timetable`.
class HomeTimetableLoader {
  const HomeTimetableLoader._();

  static Future<HomeTimetablePreviewData> loadPreviewCourses({
    Future<HomeTimetablePreviewData> Function()? loader,
  }) async {
    if (loader == null) return const HomeTimetablePreviewData();
    return loader();
  }
}
