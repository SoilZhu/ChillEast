import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Feature-agnostic exam item displayed in the timetable agenda view.
class AgendaExamItem {
  final String id;
  final String courseName;
  final DateTime? startTime;
  final DateTime? endTime;
  final String timeDisplay;
  final String location;
  final String? seatNumber;
  final String status;
  final bool isManual;
  final bool isFinished;

  const AgendaExamItem({
    required this.id,
    required this.courseName,
    this.startTime,
    this.endTime,
    required this.timeDisplay,
    required this.location,
    this.seatNumber,
    required this.status,
    this.isManual = false,
    this.isFinished = false,
  });
}

/// Feature-agnostic homework item displayed in the timetable agenda view.
class AgendaHomeworkItem {
  final String id;
  final String title;
  final String courseName;
  final DateTime? dueDate;
  final bool isCompleted;

  const AgendaHomeworkItem({
    required this.id,
    required this.title,
    required this.courseName,
    this.dueDate,
    this.isCompleted = false,
  });
}

/// Riverpod provider exposing exam items for the agenda without coupling
/// `features/timetable` to `features/exam`.
final agendaExamsProvider = Provider<AsyncValue<List<AgendaExamItem>>>((ref) {
  return const AsyncValue.data([]);
});

/// Riverpod provider exposing homework items for the agenda without coupling
/// `features/timetable` to `features/homework`.
final agendaHomeworksProvider =
    Provider<AsyncValue<List<AgendaHomeworkItem>>>((ref) {
  return const AsyncValue.data([]);
});
