import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persists and exposes the latest semester key (`yyyy-MM-dd` of
/// `firstWeekMonday`) for which the user has already opened or dismissed
/// the home semester-report banner.
class HomeSemesterReportViewedNotifier
    extends StateNotifier<AsyncValue<String?>> {
  static const String prefsKey = 'semester_report_viewed_semester_key';

  HomeSemesterReportViewedNotifier() : super(const AsyncValue.loading()) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      state = AsyncValue.data(prefs.getString(prefsKey));
    } catch (e, st) {
      if (!mounted) return;
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> markViewed(String semesterKey) async {
    state = AsyncValue.data(semesterKey);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(prefsKey, semesterKey);
    } catch (_) {
      // Ignore persistence errors; in-memory state already hides the banner.
    }
  }
}

final homeSemesterReportViewedProvider =
    StateNotifierProvider<HomeSemesterReportViewedNotifier, AsyncValue<String?>>(
  (ref) => HomeSemesterReportViewedNotifier(),
);

/// Formats a `firstWeekMonday` date into a stable `yyyy-MM-dd` semester key.
String formatHomeSemesterKey(DateTime firstWeekMonday) {
  final y = firstWeekMonday.year.toString().padLeft(4, '0');
  final m = firstWeekMonday.month.toString().padLeft(2, '0');
  final d = firstWeekMonday.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}
