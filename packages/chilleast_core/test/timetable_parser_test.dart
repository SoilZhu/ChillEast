import 'package:chilleast_core/chilleast_core.dart';
import 'package:test/test.dart';

void main() {
  group('WeekParser', () {
    test('parseWeeks handles ranges, lists, reversed ranges, and duplicates', () {
      expect(WeekParser.parseWeeks(''), isEmpty);
      expect(WeekParser.parseWeeks('1-4(周)'), [1, 2, 3, 4]);
      expect(WeekParser.parseWeeks('1,3,5,7(周)'), [1, 3, 5, 7]);
      expect(WeekParser.parseWeeks('1-3,5,7-8(周)'), [1, 2, 3, 5, 7, 8]);
      expect(WeekParser.parseWeeks('5-3(周)'), [3, 4, 5]);
    });

    test('formatWeeksRange, formatWeeks, and formatWeeksForCourse', () {
      expect(WeekParser.formatWeeksRange([1, 2, 3, 5, 7, 8]), '1-3,5,7-8');
      expect(WeekParser.formatWeeks([4]), '第4周');
      expect(WeekParser.formatWeeks([1, 2, 3, 5]), '第1-3,5周');
      expect(WeekParser.formatWeeksForCourse([1, 2, 3, 5]), '1-3,5(周)');
    });
  });

  group('CourseModel', () {
    test('serializes and deserializes JSON cleanly', () {
      const course = CourseModel(
        id: 'custom_1',
        name: '高等数学',
        teacher: '李老师',
        classroom: '一教101',
        weeks: '1-16(周)',
        periods: '01-02',
        dayOfWeek: 1,
        startPeriod: 1,
        endPeriod: 2,
      );
      expect(course.isCustom, isTrue);

      final roundtrip = CourseModel.fromJson(course.toJson());
      expect(roundtrip.id, 'custom_1');
      expect(roundtrip.name, '高等数学');
      expect(roundtrip.isCustom, isTrue);

      final updated = roundtrip.copyWith(classroom: '二教202');
      expect(updated.classroom, '二教202');
      expect(updated.teacher, '李老师');
    });
  });

  group('YdjwxtJsonParser', () {
    test('extractFirstWeekMonday calculates week 1 Monday', () {
      final monday = YdjwxtJsonParser.extractFirstWeekMonday({
        'data': [
          {
            'date': [
              {'xqid': '1', 'mxrq': '2026-03-09', 'zc': '2'},
              {'xqid': '2', 'mxrq': '2026-03-10', 'zc': '2'},
            ],
          },
        ],
      }, onError: (e) => fail('Unexpected error: $e'));
      expect(monday, DateTime(2026, 3, 2));
    });

    test('parseWeekJson and mergeWeeks parse courses and deduplicate', () {
      final week1 = YdjwxtJsonParser.parseWeekJson({
        'data': [
          {
            'courses': [
              {
                'courseName': '数据结构',
                'teacherName': '王教授',
                'classroomName': '十教302',
                'classWeek': '1-16',
                'classTime': '10304',
                'weekDay': '1',
                'jx0408id': 'c1',
              },
            ],
          },
        ],
      });
      expect(week1, hasLength(1));
      expect(week1.first.periods, '03-04');
      expect(week1.first.weeks, '1-16(周)');

      final merged = YdjwxtJsonParser.mergeWeeks([week1, week1]);
      expect(merged, hasLength(1));
    });
  });

  group('ScoreModel & SemesterModel', () {
    test('SemesterModel parses xq and compares by id', () {
      final s1 = SemesterModel(id: '2025-2026-2', name: '2025-2026-2', isActive: true);
      final s2 = SemesterModel(id: '2025-2026-2', name: 'Second');
      expect(s1.xq, '2');
      expect(s1.value, '2025-2026-2');
      expect(s1, equals(s2));

      final score = ScoreModel(courseName: '操作系统', score: '92', credit: '3.5');
      expect(score.toString(), contains('操作系统'));
    });
  });
}
