import 'package:ChillEast/app/services/home_widget_agenda_builder.dart';
import 'package:ChillEast/core/services/home_widget_service.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

CourseModel course({
  required String name,
  required int dayOfWeek,
  required String weeks,
  required int start,
  required int end,
  String classroom = '教室101',
}) {
  return CourseModel(
    id: '$name-$dayOfWeek-$start',
    name: name,
    teacher: '老师',
    classroom: classroom,
    weeks: weeks,
    periods: '0$start-0$end',
    dayOfWeek: dayOfWeek,
    startPeriod: start,
    endPeriod: end,
  );
}

HomeworkModel homework({
  required String title,
  DateTime? endTime,
  HomeworkStatus status = HomeworkStatus.pending,
}) {
  return HomeworkModel(
    id: title,
    courseName: '课程A',
    title: title,
    endTime: endTime,
    status: status,
    studentId: 'test',
  );
}

ExamScheduleModel exam({
  required String title,
  String courseName = '',
  DateTime? time,
  String? location = '教1-101',
  bool isManual = true,
}) {
  return ExamScheduleModel(
    id: title,
    title: title,
    courseName: courseName,
    time: time,
    location: location,
    isManual: isManual,
  );
}

void main() {
  group('previewDateFor', () {
    test('22 点前预览今天', () {
      final now = DateTime(2026, 9, 28, 21, 59);
      expect(HomeWidgetService.previewDateFor(now), DateTime(2026, 9, 28));
      expect(HomeWidgetService.isTomorrowPreview(now), isFalse);
    });

    test('22 点整切换到明天', () {
      final now = DateTime(2026, 9, 28, 22, 0);
      expect(HomeWidgetService.previewDateFor(now), DateTime(2026, 9, 29));
      expect(HomeWidgetService.isTomorrowPreview(now), isTrue);
    });

    test('跨月切换正确', () {
      final now = DateTime(2026, 9, 30, 23, 30);
      expect(HomeWidgetService.previewDateFor(now), DateTime(2026, 10, 1));
    });
  });

  group('filterDayCourses', () {
    final all = [
      course(name: '数学', dayOfWeek: 1, weeks: '1-16(周)', start: 1, end: 2),
      course(name: '英语', dayOfWeek: 1, weeks: '1-8(周)', start: 3, end: 4),
      course(name: '物理', dayOfWeek: 2, weeks: '1-16(周)', start: 1, end: 2),
    ];

    test('按星期与周次过滤并按节次排序', () {
      final result = HomeWidgetAgendaBuilder.filterDayCourses(all, 1, 10);
      expect(result.map((e) => e.name), ['数学']);
    });

    test('week <= 0 时不过滤周次', () {
      final result = HomeWidgetAgendaBuilder.filterDayCourses(all, 1, 0);
      expect(result.map((e) => e.name), ['数学', '英语']);
    });
  });

  group('filterFinishedCourses', () {
    test('过滤已结束课程', () {
      final courses = [
        course(name: '早课', dayOfWeek: 1, weeks: '1-16(周)', start: 1, end: 2),
        course(name: '午课', dayOfWeek: 1, weeks: '1-16(周)', start: 5, end: 6),
      ];
      // 1-2 节 08:00-09:40，10:00 时早课已结束
      final result = HomeWidgetAgendaBuilder.filterFinishedCourses(
        courses,
        const TimeOfDay(hour: 10, minute: 0),
      );
      expect(result.map((e) => e.name), ['午课']);
    });
  });

  group('filterDayHomework', () {
    test('只保留当天截止的待办', () {
      final date = DateTime(2026, 9, 28);
      final all = [
        homework(title: '今天到期', endTime: DateTime(2026, 9, 28, 23, 59)),
        homework(title: '明天到期', endTime: DateTime(2026, 9, 29, 8, 0)),
        homework(
          title: '今天但已完成',
          endTime: DateTime(2026, 9, 28, 12, 0),
          status: HomeworkStatus.completed,
        ),
        homework(title: '无截止时间'),
      ];
      final result = HomeWidgetAgendaBuilder.filterDayHomework(all, date);
      expect(result.map((e) => e.title), ['今天到期']);
    });
  });

  group('filterDayExams', () {
    test('只保留当天未过期的本学期/手动考试并按时间排序', () {
      final date = DateTime(2026, 9, 28);
      final ref = DateTime(2026, 9, 28, 7, 0);
      final all = [
        exam(title: '下午考', time: DateTime(2026, 9, 28, 14, 0)),
        exam(title: '上午考', time: DateTime(2026, 9, 28, 9, 0)),
        exam(title: '昨天考', time: DateTime(2026, 9, 27, 9, 0)),
        exam(title: '明天考', time: DateTime(2026, 9, 29, 9, 0)),
        exam(title: '无时间'),
      ];
      final result = HomeWidgetAgendaBuilder.filterDayExams(
        all,
        date,
        referenceTime: ref,
      );
      expect(result.map((e) => e.title), ['上午考', '下午考']);
    });
  });

  group('buildAgendaMap', () {
    test('按开始/截止时间混排且不超过上限，同刻考试>作业>课程，异常节次排最后', () {
      final map = HomeWidgetAgendaBuilder.buildAgendaMap(
        title: '今日日程',
        dateLine: '9月28日 周日',
        isTomorrow: false,
        emptyText: '无课',
        dayExams: [
          exam(
            title: '期中考试',
            courseName: '高数',
            time: DateTime(2026, 9, 28, 8, 0),
          ),
        ],
        dayHomework: [
          homework(title: '早8作业', endTime: DateTime(2026, 9, 28, 8, 0)),
          homework(title: '晚作业', endTime: DateTime(2026, 9, 28, 20, 0)),
        ],
        dayCourses: [
          // 1-2 节 08:00-09:40
          course(name: '数学', dayOfWeek: 1, weeks: '1-16(周)', start: 1, end: 2),
          // 5-6 节 14:30-16:10
          course(name: '物理', dayOfWeek: 1, weeks: '1-16(周)', start: 5, end: 6),
          // 异常节次 99 -> 兜底排最后
          course(name: '异常课', dayOfWeek: 1, weeks: '1-16(周)', start: 99, end: 99),
        ],
        deadlinePrefix: '截止',
        noDeadline: '无截止',
        maxItems: 5,
      );
      final items = map['items'] as List;
      expect(items.length, 5);
      // 08:00 同刻：考试 > 作业 > 课程
      expect(items[0]['kind'], 'exam');
      expect(items[0]['title'], '高数 · 期中考试');
      expect(items[0]['room'], '教1-101');
      expect(items[0]['sub'], '08:00');
      expect(items[0]['color'], HomeWidgetService.examAccent);
      expect(items[1]['kind'], 'homework');
      expect(items[1]['title'], '早8作业');
      expect(items[2]['kind'], 'course');
      expect(items[2]['title'], '数学');
      expect((items[2]['sub'] as String).contains('08:00-09:40'), isTrue);
      // 14:30 物理 -> 20:00 晚作业（异常课 99 节排最后被 maxItems=5 截断）
      expect(items[3]['title'], '物理');
      expect(items[4]['title'], '晚作业');
    });

    test('异常节次课程排在当天所有正常时间条目之后', () {
      final map = HomeWidgetAgendaBuilder.buildAgendaMap(
        title: '今日日程',
        dateLine: '9月28日 周一',
        isTomorrow: false,
        emptyText: '无课',
        dayHomework: [
          homework(title: '晚作业', endTime: DateTime(2026, 9, 28, 23, 59)),
        ],
        dayCourses: [
          course(name: '异常课', dayOfWeek: 1, weeks: '1-16(周)', start: 0, end: 0),
          course(name: '早课', dayOfWeek: 1, weeks: '1-16(周)', start: 1, end: 2),
        ],
        deadlinePrefix: '截止',
        noDeadline: '无截止',
      );
      final items = map['items'] as List;
      expect(items.map((e) => e['title']), ['早课', '晚作业', '异常课']);
    });

    test('传入 targetDate 时正确生成 endTimeMs', () {
      final target = DateTime(2026, 9, 28);
      final examTime = DateTime(2026, 9, 28, 8, 0);
      final hwDeadline = DateTime(2026, 9, 28, 20, 0);
      final map = HomeWidgetAgendaBuilder.buildAgendaMap(
        title: '今日日程',
        dateLine: '9月28日 周一',
        isTomorrow: false,
        emptyText: '无课',
        dayExams: [
          exam(title: '考试1', time: examTime),
        ],
        dayHomework: [
          homework(title: '作业1', endTime: hwDeadline),
        ],
        dayCourses: [
          // 1-2 节，结束于 09:40
          course(name: '数学', dayOfWeek: 1, weeks: '1-16(周)', start: 1, end: 2),
        ],
        deadlinePrefix: '截止',
        noDeadline: '无截止',
        targetDate: target,
      );
      final items = map['items'] as List;
      expect(items[0]['kind'], 'exam');
      expect(items[0]['endTimeMs'], examTime.millisecondsSinceEpoch);
      final expectedCourseEnd = DateTime(2026, 9, 28, 9, 40).millisecondsSinceEpoch;
      expect(items[1]['kind'], 'course');
      expect(items[1]['endTimeMs'], expectedCourseEnd);
      expect(items[2]['kind'], 'homework');
      expect(items[2]['endTimeMs'], hwDeadline.millisecondsSinceEpoch);
    });
  });

  group('extractAlarmTimestamps', () {
    test('正确提取并过滤未来的闹钟节点（下课时刻、作业截止、22:00、00:00）', () {
      final now = DateTime(2026, 9, 28, 10, 0);
      final days = [
        {
          'date': '2026-09-28',
          'dateLine': '9月28日 星期一',
          'items': [
            // 已过期的早课 09:40
            {
              'kind': 'course',
              'title': '早课',
              'endTimeMs': DateTime(2026, 9, 28, 9, 40).millisecondsSinceEpoch,
            },
            // 未过期的午课 11:45
            {
              'kind': 'course',
              'title': '午课',
              'endTimeMs': DateTime(2026, 9, 28, 11, 45).millisecondsSinceEpoch,
            },
            // 未过期的晚作业 21:00
            {
              'kind': 'homework',
              'title': '晚作业',
              'endTimeMs': DateTime(2026, 9, 28, 21, 0).millisecondsSinceEpoch,
            },
          ],
        },
        {
          'date': '2026-09-29',
          'dateLine': '9月29日 星期二',
          'items': [
            {
              'kind': 'course',
              'title': '明日早课',
              'endTimeMs': DateTime(2026, 9, 29, 9, 40).millisecondsSinceEpoch,
            },
          ],
        },
      ];

      final alarms = HomeWidgetService.extractAlarmTimestamps(now: now, days: days);

      // 早课 09:40 已经过去，不应该出现在闹钟中
      final pastCourseAlarm = DateTime(2026, 9, 28, 9, 40, 1).millisecondsSinceEpoch;
      expect(alarms.contains(pastCourseAlarm), isFalse);

      // 9/28 11:45 + 1s 的下课闹钟
      final lunchCourseAlarm = DateTime(2026, 9, 28, 11, 45, 1).millisecondsSinceEpoch;
      expect(alarms.contains(lunchCourseAlarm), isTrue);

      // 9/28 21:00 + 1s 的作业截止闹钟
      final hwAlarm = DateTime(2026, 9, 28, 21, 0, 1).millisecondsSinceEpoch;
      expect(alarms.contains(hwAlarm), isTrue);

      // 9/28 22:00:01 的切明日闹钟
      final tonightAlarm = DateTime(2026, 9, 28, 22, 0, 1).millisecondsSinceEpoch;
      expect(alarms.contains(tonightAlarm), isTrue);

      // 9/29 00:00:01 的跨天闹钟
      final tomorrowMidnightAlarm = DateTime(2026, 9, 29, 0, 0, 1).millisecondsSinceEpoch;
      expect(alarms.contains(tomorrowMidnightAlarm), isTrue);

      // 闹钟列表必须升序排列
      for (int i = 0; i < alarms.length - 1; i++) {
        expect(alarms[i] <= alarms[i + 1], isTrue);
      }
    });
  });

  group('courseColorFor', () {
    test('同一课程名颜色稳定且为有效 ARGB', () {
      final a = HomeWidgetAgendaBuilder.courseColorFor('高等数学');
      final b = HomeWidgetAgendaBuilder.courseColorFor('高等数学');
      expect(a, b);
      expect(a & 0xFF000000, 0xFF000000);
      expect(HomeWidgetService.coursePalette.contains(a), isTrue);
    });
  });

  group('buildQuickMap', () {
    test('非法 id 被过滤，少于 4 个不自动补齐（留空）', () {
      final map = HomeWidgetService.buildQuickMap(
        ids: const ['vpn', 'not_exist'],
        labelOf: (id) => id,
      );
      final items = map['items'] as List;
      expect(items.length, 1);
      expect(items[0]['id'], 'vpn');
    });

    test('少于 4 个时保留指定数量（留空）', () {
      final map = HomeWidgetService.buildQuickMap(
        ids: const ['payment_code', 'library'],
        labelOf: (id) => id,
      );
      final items = map['items'] as List;
      expect(items.length, 2);
      expect(items[0]['id'], 'payment_code');
      expect(items[1]['id'], 'library');
    });

    test('超过 4 个时截断', () {
      final map = HomeWidgetService.buildQuickMap(
        ids: const [
          'payment_code',
          'library',
          'empty_classroom',
          'bus',
          'score',
          'vpn',
        ],
        labelOf: (id) => id,
      );
      expect((map['items'] as List).length, 4);
    });
  });

  group('getWidgetQuickIds', () {
    test('空列表或全为无效 id 时回退默认 4 项', () async {
      SharedPreferences.setMockInitialValues({
        HomeWidgetService.quickIdsKey: '[]',
      });
      final emptyResult = await HomeWidgetService().getWidgetQuickIds();
      expect(emptyResult, HomeWidgetService.defaultQuickIds);

      SharedPreferences.setMockInitialValues({
        HomeWidgetService.quickIdsKey: '["legacy_removed_id"]',
      });
      final legacyResult = await HomeWidgetService().getWidgetQuickIds();
      expect(legacyResult, HomeWidgetService.defaultQuickIds);
    });
  });

  group('buildWeekMap', () {
    test('按格式输出周课表标题、周次与课程字段', () {
      final courses = [
        course(
          name: '数据结构',
          dayOfWeek: 1,
          weeks: '1-16(周)',
          start: 1,
          end: 2,
          classroom: '教1-201',
        ),
        course(
          name: '高数',
          dayOfWeek: 3,
          weeks: '1-16(周)',
          start: 3,
          end: 4,
          classroom: ' ',
        ),
      ];
      final map = HomeWidgetAgendaBuilder.buildWeekMap(
        title: '课表',
        weekBadge: '第8周',
        todayWeekday: 1,
        weekCourses: courses,
      );
      expect(map['title'], '课表');
      expect(map['weekBadge'], '第8周');
      expect(map['todayWeekday'], 1);
      final list = map['courses'] as List;
      expect(list.length, 2);
      expect(list[0]['dayOfWeek'], 1);
      expect(list[0]['startPeriod'], 1);
      expect(list[0]['endPeriod'], 2);
      expect(list[0]['name'], '数据结构');
      expect(list[0]['room'], '教1-201');
      expect(list[0]['color'], HomeWidgetAgendaBuilder.courseColorFor('数据结构'));
      expect(list[1]['room'], '');
    });
  });

  group('buildBalanceMap & isSupportedWidgetAction', () {
    test('未绑定宿舍且无校园卡缓存时输出占位与提示', () {
      final map = HomeWidgetService.buildBalanceMap(
        cardTitle: '校园卡余额',
        cardSubtitle: '校园卡充值',
        cardBalance: null,
        hasCardInfo: false,
        electricityTitle: '宿舍电费',
        unboundTitle: '未绑定宿舍',
        unboundHint: '点击设置宿舍',
        rooms: const [],
      );
      final card = map['card'] as Map<String, dynamic>;
      expect(card['balanceText'], '¥--');
      expect(card['hasInfo'], isFalse);

      final ele = map['electricity'] as Map<String, dynamic>;
      expect(ele['unboundTitle'], '未绑定宿舍');
      expect(ele['unboundHint'], '点击设置宿舍');
      expect(ele['rooms'], isEmpty);
    });

    test('双宿舍场景正确格式化余额并按 <= 10.0 标记低余额', () {
      final map = HomeWidgetService.buildBalanceMap(
        cardTitle: '校园卡余额',
        cardSubtitle: '张三 · 20230001',
        cardBalance: '128.50',
        hasCardInfo: true,
        electricityTitle: '宿舍电费',
        unboundTitle: '未绑定宿舍',
        unboundHint: '点击设置宿舍',
        rooms: const [
          {
            'slot': 0,
            'title': '南校区',
            'subtitle': '12舍 304',
            'shortName': '12舍 304',
            'rawBalance': '10.0',
          },
          {
            'slot': 1,
            'title': '北校区',
            'subtitle': '8舍 102',
            'shortName': '8舍 102',
            'rawBalance': '45.2',
          },
        ],
      );
      final card = map['card'] as Map<String, dynamic>;
      expect(card['balanceText'], '¥128.50');
      expect(card['hasInfo'], isTrue);

      final rooms = (map['electricity'] as Map)['rooms'] as List;
      expect(rooms.length, 2);
      expect(rooms[0]['balanceText'], '¥10.00');
      expect(rooms[0]['isLow'], isTrue);
      expect(rooms[1]['balanceText'], '¥45.20');
      expect(rooms[1]['isLow'], isFalse);
    });

    test('支持电费槽位跳转动作', () {
      expect(HomeWidgetService.isSupportedWidgetAction('recharge'), isTrue);
      expect(HomeWidgetService.isSupportedWidgetAction('ele_recharge'), isTrue);
      expect(HomeWidgetService.isSupportedWidgetAction('ele_recharge_0'), isTrue);
      expect(HomeWidgetService.isSupportedWidgetAction('ele_recharge_1'), isTrue);
      expect(HomeWidgetService.isSupportedWidgetAction('unknown_action'), isFalse);
    });
  });
}
