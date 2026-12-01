/// Semester date range calculation utilities.
class SemesterUtils {
  SemesterUtils._();

  /// Determines whether [date] falls within the university semester of [referenceTime].
  ///
  /// When [firstWeekMonday] is provided, uses `[firstWeekMonday - 14d, firstWeekMonday + 26w]`.
  static bool isCurrentSemester(
    DateTime date, {
    DateTime? firstWeekMonday,
    DateTime? referenceTime,
  }) {
    if (firstWeekMonday != null) {
      final actualMonday = DateTime(
        firstWeekMonday.year,
        firstWeekMonday.month,
        firstWeekMonday.day,
      );
      final start = actualMonday.subtract(const Duration(days: 14));
      final end = actualMonday.add(const Duration(days: 26 * 7));
      return !date.isBefore(start) && !date.isAfter(end);
    }

    final ref = referenceTime ?? DateTime.now();
    final year = ref.year;
    final month = ref.month;

    // Autumn semester: Aug 1 ~ Feb 15; Spring semester: Feb 16 ~ Jul 31.
    if (month >= 8 || month == 1 || (month == 2 && ref.day <= 15)) {
      final startYear = month <= 2 ? year - 1 : year;
      final start = DateTime(startYear, 8, 1);
      final end = DateTime(startYear + 1, 2, 15, 23, 59, 59);
      return !date.isBefore(start) && !date.isAfter(end);
    } else {
      final start = DateTime(year, 2, 16);
      final end = DateTime(year, 7, 31, 23, 59, 59);
      return !date.isBefore(start) && !date.isAfter(end);
    }
  }
}
