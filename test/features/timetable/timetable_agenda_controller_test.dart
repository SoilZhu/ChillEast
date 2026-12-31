import 'package:ChillEast/features/exam/services/exam_storage.dart';
import 'package:ChillEast/features/timetable/controllers/timetable_agenda_controller.dart';
import 'package:ChillEast/features/timetable/models/timetable_agenda_item.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TimetableAgendaController.buildAgendaTimeline', () {
    final firstWeekMonday = DateTime(2026, 9, 7);

    test('omits day rows that only contain expired exams', () {
      final examDay = DateTime(2026, 9, 11, 14, 0); // Week 1 Friday
      final result = TimetableAgendaController.buildAgendaTimeline(
        firstWeekMonday: firstWeekMonday,
        courses: const [],
        externalItems: [
          TimetableAgendaItem(
            kind: TimetableAgendaItemKind.exam,
            id: 'expired-exam',
            title: '期末考试',
            courseName: '高等数学',
            time: examDay,
            isCurrentSemester: true,
            isExpired: true,
          ),
        ],
      );

      expect(result.timeline, isEmpty);
      expect(result.todayIndex, -1);
    });

    test('keeps same-day exams after start time when using ExamStorage.isExamExpired', () {
      final examStart = DateTime(2026, 9, 11, 14, 0); // Week 1 Friday
      final afterStartSameDay = DateTime(2026, 9, 11, 16, 8);
      final exam = ExamScheduleModel(
        id: 'same-day-exam',
        title: '期末考试',
        courseName: '高等数学',
        time: examStart,
      );

      expect(ExamStorage.isExamExpired(exam, afterStartSameDay), isFalse);

      final result = TimetableAgendaController.buildAgendaTimeline(
        firstWeekMonday: firstWeekMonday,
        courses: const [],
        externalItems: [
          TimetableAgendaItem(
            kind: TimetableAgendaItemKind.exam,
            id: exam.id,
            title: exam.title,
            courseName: exam.courseName,
            time: exam.time,
            isCurrentSemester: true,
            isExpired: ExamStorage.isExamExpired(exam, afterStartSameDay),
          ),
        ],
      );

      expect(result.timeline.length, 1);
      expect(result.timeline.first.key, DateTime(2026, 9, 11));
      expect(result.timeline.first.value, isEmpty);
    });

    test('marks exam expired starting the next day', () {
      final examStart = DateTime(2026, 9, 11, 14, 0);
      final nextDayMidnight = DateTime(2026, 9, 12, 0, 0);
      final exam = ExamScheduleModel(
        id: 'yesterday-exam',
        title: '期末考试',
        courseName: '高等数学',
        time: examStart,
      );

      expect(ExamStorage.isExamExpired(exam, nextDayMidnight), isTrue);
    });
  });
}
