import 'package:flutter_riverpod/flutter_riverpod.dart';

enum TimetableAgendaItemKind { exam, homework }

/// Feature-agnostic agenda item rendered in [TimetableAgendaView] alongside
/// courses, decoupling `features/timetable` from `exam` and `homework`.
class TimetableAgendaItem {
  final TimetableAgendaItemKind kind;
  final String id;
  final String title;
  final String courseName;
  final DateTime? time;
  final String? location;
  final String status;
  final String detailUrl;
  final bool isCurrentSemester;
  final bool isExpired;
  final bool isPending;

  const TimetableAgendaItem({
    required this.kind,
    required this.id,
    required this.title,
    required this.courseName,
    this.time,
    this.location,
    this.status = '',
    this.detailUrl = '',
    this.isCurrentSemester = true,
    this.isExpired = false,
    this.isPending = true,
  });
}

/// Overridable provider supplying external agenda items (e.g. exams, homework)
/// without coupling `features/timetable` to `features/exam` or `features/homework`.
final timetableExternalAgendaItemsProvider =
    Provider<List<TimetableAgendaItem>>((ref) => const []);

/// Overridable hook invoked after manual timetable refresh (e.g. to refresh exams).
final timetablePostRefreshHookProvider =
    Provider<void Function()?>((ref) => null);
