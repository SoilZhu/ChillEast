import 'package:ChillEast/features/semester_report/services/semester_report_calculator.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SemesterReportCalculator.parseWeeks', () {
    test('parses ranges, odd/even markers, and individual weeks', () {
      expect(
        SemesterReportCalculator.parseWeeks('1-4(周)', maxWeek: 16),
        equals({1, 2, 3, 4}),
      );
      expect(
        SemesterReportCalculator.parseWeeks('1-6(单)', maxWeek: 16),
        equals({1, 3, 5}),
      );
      expect(
        SemesterReportCalculator.parseWeeks('1-6(双)', maxWeek: 16),
        equals({2, 4, 6}),
      );
      expect(
        SemesterReportCalculator.parseWeeks('1,3,10-12', maxWeek: 11),
        equals({1, 3, 10, 11}),
      );
    });
  });

  group('SemesterReportCalculator.computeCourseStats', () {
    test('computes early8, evening, weekend, periods, and hours', () {
      final courses = [
        const CourseModel(
          id: 'c1',
          name: '高等数学',
          teacher: '张老师',
          classroom: '一教101',
          weeks: '1-10(周)',
          periods: '01-02',
          dayOfWeek: 1,
          startPeriod: 1,
          endPeriod: 2,
        ),
        const CourseModel(
          id: 'c2',
          name: '大学英语',
          teacher: '李老师',
          classroom: '二教202',
          weeks: '1-4(周)',
          periods: '09-10',
          dayOfWeek: 6,
          startPeriod: 9,
          endPeriod: 10,
        ),
      ];

      final stats = SemesterReportCalculator.computeCourseStats(
        courses,
        upToWeek: 16,
      );

      expect(stats.earlyEightCount, 10);
      expect(stats.eveningClassCount, 4);
      expect(stats.weekendClassCount, 4);
      expect(stats.totalSessions, 14);
      expect(stats.totalPeriods, 28);
      expect(stats.totalHours, closeTo(21.0, 0.01));
      expect(stats.topClassroom, '一教101');
    });
  });

  group('SemesterReportCalculator.computeTransactionStats', () {
    test('computes total amount, count, top merchant, and latest time', () {
      final records = [
        const TransactionRecord(
          merchantName: '芷兰一楼麻辣烫',
          amount: '15.50',
          time: '2026-10-12 12:15:00',
        ),
        const TransactionRecord(
          merchantName: '芷兰一楼麻辣烫',
          amount: '12.00',
          time: '2026-10-13 22:45:00',
        ),
        const TransactionRecord(
          merchantName: '丰泽食堂',
          amount: '-10.50',
          time: '2026-10-14 00:10:00',
        ),
      ];

      final stats = SemesterReportCalculator.computeTransactionStats(records);

      expect(stats.consumeCount, 3);
      expect(stats.totalConsumeAmount, closeTo(38.0, 0.01));
      expect(stats.topMerchant, '芷兰一楼麻辣烫');
      expect(stats.topMerchantCount, 2);
      expect(stats.latestConsumeTime, '00:10');
    });
  });

  group('SemesterReportCalculator.computeRepairStats', () {
    test('filters repair orders within semester window', () {
      final orders = [
        RepairOrder(
          id: 'r1',
          code: 'BX001',
          title: '空调漏水',
          description: '制冷滴水',
          catalog: '后勤报修',
          status: '已完工',
          statusId: 'done',
          createdAt: DateTime(2026, 10, 5),
          closedAt: DateTime(2026, 10, 6),
          department: '后勤处',
        ),
        RepairOrder(
          id: 'r2',
          code: 'BX002',
          title: '断网',
          description: '无法连接',
          catalog: '校园网络报修',
          status: '已完工',
          statusId: 'done',
          createdAt: DateTime(2026, 6, 1),
          closedAt: DateTime(2026, 6, 2),
          department: '信息中心',
        ),
        const RepairOrder(
          id: 'r3',
          code: 'BX003',
          title: '历史无日期单',
          description: '未知时间',
          catalog: '后勤报修',
          status: '已完工',
          statusId: 'done',
          createdAt: null,
          closedAt: null,
          department: '后勤处',
        ),
      ];

      final stats = SemesterReportCalculator.computeRepairStats(
        orders,
        startDate: DateTime(2026, 9, 1),
        endDate: DateTime(2026, 12, 31),
      );

      expect(stats.repairCount, 1);
      expect(stats.topCategory, '后勤报修');
    });
  });

  group('SemesterReportCalculator.computeLibraryStats', () {
    test('counts reservations in window and sums learnDurationMs in hours', () {
      final records = [
        LibraryReserveModel(
          id: 1,
          roomId: 10,
          deptId: 1,
          seatNum: '001',
          startTime: DateTime(2026, 10, 10, 9, 0),
          endTime: DateTime(2026, 10, 10, 12, 0),
          status: 2,
          firstLevelName: '图书馆',
          secondLevelName: '5楼',
          thirdLevelName: '自习室',
          today: '2026-10-10',
          learnDurationMs: 5400000, // 1.5h
        ),
        LibraryReserveModel(
          id: 2,
          roomId: 10,
          deptId: 1,
          seatNum: '002',
          startTime: DateTime(2026, 10, 11, 9, 0),
          endTime: DateTime(2026, 10, 11, 11, 0),
          status: 7,
          firstLevelName: '图书馆',
          secondLevelName: '5楼',
          thirdLevelName: '自习室',
          today: '2026-10-11',
          learnDurationMs: 0,
        ),
        LibraryReserveModel(
          id: 3,
          roomId: 10,
          deptId: 1,
          seatNum: '003',
          startTime: DateTime(2026, 8, 15, 9, 0),
          endTime: DateTime(2026, 8, 15, 11, 0),
          status: 2,
          firstLevelName: '图书馆',
          secondLevelName: '5楼',
          thirdLevelName: '自习室',
          today: '2026-08-15',
          learnDurationMs: 7200000, // outside window
        ),
      ];

      final stats = SemesterReportCalculator.computeLibraryStats(
        records,
        startDate: DateTime(2026, 9, 1),
        endDate: DateTime(2026, 12, 31),
      );

      expect(stats.reserveCount, 2);
      expect(stats.totalHours, closeTo(1.5, 0.001));
    });
  });

  group('SemesterReportCalculator.computeHomeworkStats', () {
    test('counts completed and archived homework within semester window', () {
      final items = [
        HomeworkModel(
          id: 'h1',
          courseName: '高等数学',
          title: '第一次作业',
          status: HomeworkStatus.completed,
          studentId: '2026001',
          createdAt: DateTime(2026, 10, 1),
        ),
        HomeworkModel(
          id: 'h2',
          courseName: '大学英语',
          title: '第二次作业',
          status: HomeworkStatus.archived,
          studentId: '2026001',
          endTime: DateTime(2026, 11, 1),
        ),
        HomeworkModel(
          id: 'h3',
          courseName: '线性代数',
          title: '待完成作业',
          status: HomeworkStatus.pending,
          studentId: '2026001',
          endTime: DateTime(2026, 12, 20),
        ),
        HomeworkModel(
          id: 'h4',
          courseName: '上学期课程',
          title: '旧作业',
          status: HomeworkStatus.completed,
          studentId: '2026001',
          createdAt: DateTime(2026, 6, 1),
        ),
      ];

      final stats = SemesterReportCalculator.computeHomeworkStats(
        items,
        startDate: DateTime(2026, 9, 1),
        endDate: DateTime(2026, 12, 31),
      );

      expect(stats.totalCount, 3);
      expect(stats.completedCount, 2);
    });
  });

  group('SemesterReportCalculator.computeNoticeStats', () {
    test('counts notices in window and calculates read count', () {
      const messages = [
        MessageModel(
          idCode: 'm1',
          title: '期中考试通知',
          content: '',
          createrName: '教务处',
          sendTime: '2026-10-15 09:00',
          isRead: true,
          hasRedDot: false,
          countAll: 100,
          countRead: 80,
        ),
        MessageModel(
          idCode: 'm2',
          title: '选课通知',
          content: '',
          createrName: '教务处',
          sendTime: '2026-11-20 14:30',
          isRead: false,
          hasRedDot: true,
          countAll: 100,
          countRead: 50,
        ),
        MessageModel(
          idCode: 'm3',
          title: '暑假放假通知',
          content: '',
          createrName: '校办',
          sendTime: '2026-07-01 10:00',
          isRead: true,
          hasRedDot: false,
          countAll: 100,
          countRead: 99,
        ),
      ];

      final stats = SemesterReportCalculator.computeNoticeStats(
        messages,
        startDate: DateTime(2026, 9, 1),
        endDate: DateTime(2026, 12, 31),
      );

      expect(stats.totalCount, 2);
      expect(stats.readCount, 1);
      expect(stats.readPercent, 50);
    });
  });
}
