import 'dart:convert';
import 'dart:io';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:chilleast_server/chilleast_server.dart';
import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:test/test.dart';

class _FakeTimetableGateway implements TimetableGateway {
  @override
  Future<Map<String, dynamic>> fetchRawWeekJson(int week) async =>
      <String, dynamic>{'week': week, 'items': <Object>[]};

  @override
  Future<TimetableFetchResult> fetchSemesterTimetable({
    int maxWeeks = 20,
    DateTime? firstWeekMonday,
    void Function(String progress)? onProgress,
  }) async {
    return const TimetableFetchResult(
      weeksFetched: 20,
      courses: [
        CourseModel(
          id: 'c-1',
          name: '高等数学',
          teacher: '张老师',
          classroom: '十教101',
          weeks: '1-3(周)',
          periods: '01-02',
          dayOfWeek: 1,
          startPeriod: 1,
          endPeriod: 2,
        ),
      ],
    );
  }
}

class _FakeScoreGateway implements ScoreGateway {
  @override
  Future<List<SemesterModel>> fetchSemesterList() async => [
        SemesterModel(id: '2025-2026-1', name: '2025-2026-1', isActive: true),
        SemesterModel(id: '2024-2025-2', name: '2024-2025-2', isActive: false),
      ];

  @override
  Future<List<ScoreModel>> fetchScores({required String semester}) async => [
        ScoreModel(
          courseName: '高等数学 ($semester)',
          score: '92',
          credit: '4.0',
        ),
      ];
}

class _FakeExamGateway implements ExamGateway {
  @override
  Future<List<Map<String, String>>> fetchExamListItems() async => const [];

  @override
  Future<ExamDetailInfo?> fetchExamDetail(String taskUrl) async => null;

  @override
  Future<List<ExamScheduleModel>> fetchExams({DateTime? now}) async => [
        ExamScheduleModel(
          id: 'exam-1',
          title: '期末考试',
          courseName: '线性代数',
          time: DateTime(2026, 1, 10, 9, 0),
          endTime: DateTime(2026, 1, 10, 11, 0),
          location: '十教202',
        ),
      ];
}

class _FakeClassroomGateway implements ClassroomGateway {
  @override
  Future<ClassroomInquiryOptions> fetchOptions() async =>
      const ClassroomInquiryOptions(
        buildings: ['十教', '十一教'],
        sections: ['1-2', '3-4'],
        weeks: ['1', '2'],
        days: [
          {'label': '星期一', 'value': '1'},
        ],
      );

  @override
  Future<List<ClassroomModel>> queryClassrooms({
    required String building,
    required String week,
    required String jc,
    required String day,
  }) async =>
      const [ClassroomModel(jsmc: '十教101', zws: '120')];
}

class _FakeHomeworkGateway implements HomeworkGateway {
  @override
  Future<List<HomeworkModel>> fetchHomeworkList({
    required String studentId,
    DateTime? now,
  }) async =>
      const [
        HomeworkModel(
          id: 'hw-1',
          courseName: '数据结构',
          title: '第一次作业',
          status: HomeworkStatus.pending,
          studentId: '20230001',
        ),
        HomeworkModel(
          id: 'hw-2',
          courseName: '操作系统',
          title: '实验报告',
          status: HomeworkStatus.completed,
          studentId: '20230001',
        ),
      ];
}

class _FakeNoticeGateway implements NoticeGateway {
  @override
  Future<NoticeResult> fetchMessageList({String? lastValue, int? year}) async =>
      const NoticeResult(
        messages: [
          MessageModel(
            idCode: 'n-1',
            title: '选课通知',
            content: '请按时选课',
            createrName: '教务处',
            sendTime: '2026-01-01 10:00',
            isRead: false,
            hasRedDot: true,
            countAll: 100,
            countRead: 50,
            uuid: 'uuid-1',
          ),
        ],
        nextLastValue: 'cursor-1',
        hasMore: true,
      );

  @override
  Future<Map<String, dynamic>> fetchNoticeDetail(String uuid) async =>
      <String, dynamic>{'uuid': uuid, 'title': '选课通知'};

  @override
  Future<void> setNoticeRead(String noticeId) async {}
}

class _FakeLibraryGateway implements LibraryGateway {
  @override
  Future<LibraryIndexData> fetchIndexData() async => LibraryIndexData(
        curReserves: [
          LibraryReserveModel(
            id: 101,
            roomId: 14087,
            deptId: 33430,
            seatNum: '012',
            startTime: DateTime(2026, 1, 1, 8, 0),
            endTime: DateTime(2026, 1, 1, 12, 0),
            status: 1,
            firstLevelName: '主馆',
            secondLevelName: '二楼',
            thirdLevelName: '二楼自习室',
            today: '2026-01-01',
          ),
        ],
        nearReserves: const [],
      );

  @override
  Future<List<LibraryRoomModel>> fetchRoomList({required String day}) async => [
        LibraryRoomModel(
          id: 14087,
          firstLevelName: '主馆',
          secondLevelName: '二楼',
          thirdLevelName: '二楼自习室',
          capacity: 100,
          reserveBeforeDay: 1,
          reserveBeforeTime: '18:00',
          reserveAfterDay: -1,
          reserveAfterTime: '12:00',
          deptId: 33430,
          gridStyle: 1,
        ),
      ];

  @override
  Future<Map<String, dynamic>> checkReserveWindow({
    required int roomId,
    required String day,
  }) async =>
      const {'open': true};

  @override
  Future<LibrarySeatGridData> fetchSeatGrid({required int roomId}) async =>
      LibrarySeatGridData(
        roomId: roomId,
        rows: 10,
        cols: 10,
        seats: [
          LibrarySeatItem(
            id: 1,
            roomId: roomId,
            seatNum: '012',
            x: 1,
            y: 1,
            reserveStatus: 0,
          ),
        ],
        obstacles: const [],
        seatMapByNum: const {},
        seatMapByCoord: const {},
        obstacleMapByCoord: const {},
      );

  @override
  Future<Set<String>> fetchUsedSeats({
    required int roomId,
    required String startTime,
    required String endTime,
    required String day,
  }) async =>
      {'001', '002'};

  @override
  Future<LibraryReserveModel> submitReservation({
    required int roomId,
    required String seatNum,
    required String day,
    required String startTime,
    required String endTime,
  }) async =>
      LibraryReserveModel(
        id: 202,
        roomId: roomId,
        deptId: 33430,
        seatNum: seatNum,
        startTime: DateTime(2026, 1, 1, 8, 0),
        endTime: DateTime(2026, 1, 1, 12, 0),
        status: 0,
        firstLevelName: '主馆',
        secondLevelName: '二楼',
        thirdLevelName: '二楼自习室',
        today: day,
      );

  @override
  Future<List<String>> fetchLevels({
    required int type,
    String? firstLevelName,
    String? secondLevelName,
  }) async =>
      const ['主馆', '二楼'];

  @override
  Future<Map<String, dynamic>> fetchLiveStartEndTime() async =>
      const {'startTime': '08:00', 'endTime': '22:00'};

  @override
  Future<LibraryMatchedSeatModel> matchSeat({
    required String startTime,
    required String endTime,
    String firstLevelName = '',
    String secondLevelName = '',
    String thirdLevelName = '',
  }) async =>
      LibraryMatchedSeatModel(
        roomId: 14087,
        seatNum: '055',
        firstLevelName: '主馆',
        secondLevelName: '二楼',
        thirdLevelName: '自习室',
        startTime: DateTime(2026, 1, 1, 8, 0),
        endTime: DateTime(2026, 1, 1, 12, 0),
        duration: '4小时',
      );

  @override
  Future<LibraryReserveModel> submitQuickReservation({
    required int roomId,
    required String seatNum,
    required String day,
    required String startTime,
    required String endTime,
  }) =>
      submitReservation(
        roomId: roomId,
        seatNum: seatNum,
        day: day,
        startTime: startTime,
        endTime: endTime,
      );

  @override
  Future<bool> cancelReservation(int reserveId) async => true;

  @override
  Future<bool> signInSeat(LibraryReserveModel reserve) async => true;

  @override
  Future<bool> signBackSeat(
    LibraryReserveModel reserve, {
    String? objectId,
  }) async =>
      true;
}

class _FakeLibraryBookGateway implements LibraryBookGateway {
  @override
  Future<LibraryBookSearchResult> searchBooks({
    required String keyword,
    String searchType = 'title',
    CancelToken? cancelToken,
    void Function(int current, int total)? onProgress,
  }) async =>
      const LibraryBookSearchResult(
        books: [
          LibraryBook(
            detailParam: 'opac-1',
            title: '深入理解计算机系统',
            author: 'Randal E. Bryant',
          ),
        ],
        totalCount: 1,
        totalPages: 1,
      );

  @override
  Future<LibraryBookDetail> fetchBookDetail(LibraryBook book) async =>
      const LibraryBookDetail(
        title: '深入理解计算机系统',
        author: 'Randal E. Bryant',
        holdings: [
          LibraryBookHolding(
            barcode: 'B001',
            status: '在库',
            location: '主馆三楼',
          ),
        ],
      );
}

void main() {
  group('Academic, study, notice, and library routes', () {
    late HttpServer server;
    late Uri baseUri;

    setUp(() async {
      final handler = createCampusServerHandler(
        electricityGateway: MockElectricityGateway(),
        timetableGateway: _FakeTimetableGateway(),
        scoreGateway: _FakeScoreGateway(),
        examGateway: _FakeExamGateway(),
        classroomGateway: _FakeClassroomGateway(),
        homeworkGateway: _FakeHomeworkGateway(),
        noticeGateway: _FakeNoticeGateway(),
        libraryGateway: _FakeLibraryGateway(),
        libraryBookGateway: _FakeLibraryBookGateway(),
      );
      server = await shelf_io.serve(handler, '127.0.0.1', 0);
      baseUri = Uri.parse('http://127.0.0.1:${server.port}');
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('/api/academic/* endpoints return expected envelopes', () async {
      final ttRes = await http.get(baseUri.resolve('/api/academic/timetable'));
      expect(ttRes.statusCode, 200);
      final ttData = (jsonDecode(ttRes.body) as Map)['data'] as Map;
      expect(ttData['weeksFetched'], 20);
      expect((ttData['courses'] as List).length, 1);

      final semRes = await http.get(baseUri.resolve('/api/academic/semesters'));
      expect(semRes.statusCode, 200);
      expect(((jsonDecode(semRes.body) as Map)['data'] as List).length, 2);

      final scoreRes = await http.get(
        baseUri.resolve('/api/academic/scores?semester=2025-2026-1'),
      );
      expect(scoreRes.statusCode, 200);
      final scoreData = (jsonDecode(scoreRes.body) as Map)['data'] as Map;
      expect(scoreData['semester'], '2025-2026-1');
      expect((scoreData['scores'] as List).length, 1);

      final examRes = await http.get(baseUri.resolve('/api/academic/exams'));
      expect(examRes.statusCode, 200);
      expect(((jsonDecode(examRes.body) as Map)['data'] as List).length, 1);

      final optRes =
          await http.get(baseUri.resolve('/api/academic/classrooms'));
      expect(optRes.statusCode, 200);
      expect(((jsonDecode(optRes.body) as Map)['data'] as Map)['isOptions'],
          isTrue);

      final clsRes = await http.get(
        baseUri.resolve(
          '/api/academic/classrooms?building=十教&week=1&section=1-2&day=1',
        ),
      );
      expect(clsRes.statusCode, 200);
      expect(
        (((jsonDecode(clsRes.body) as Map)['data'] as Map)['classrooms']
                as List)
            .length,
        1,
      );
    });

    test('/api/study/homework and /api/campus/notices* filter and paginate',
        () async {
      final pendingRes =
          await http.get(baseUri.resolve('/api/study/homework?status=pending'));
      expect(pendingRes.statusCode, 200);
      final pendingList = (jsonDecode(pendingRes.body) as Map)['data'] as List;
      expect(pendingList.length, 1);
      expect((pendingList.first as Map)['title'], '第一次作业');

      final allRes =
          await http.get(baseUri.resolve('/api/study/homework?status=all'));
      expect(((jsonDecode(allRes.body) as Map)['data'] as List).length, 2);

      final noticesRes =
          await http.get(baseUri.resolve('/api/campus/notices'));
      expect(noticesRes.statusCode, 200);
      final noticesData = (jsonDecode(noticesRes.body) as Map)['data'] as Map;
      expect(noticesData['hasMore'], isTrue);
      expect((noticesData['messages'] as List).length, 1);

      final detailRes = await http.get(
        baseUri.resolve('/api/campus/notices/detail?uuid=uuid-1'),
      );
      expect(detailRes.statusCode, 200);
      expect(
        ((jsonDecode(detailRes.body) as Map)['data'] as Map)['uuid'],
        'uuid-1',
      );
    });

    test('/api/library/* seat & book endpoints work end-to-end', () async {
      final seatsRes = await http.get(baseUri.resolve('/api/library/seats'));
      expect(seatsRes.statusCode, 200);
      expect(
        (((jsonDecode(seatsRes.body) as Map)['data'] as Map)['curReserves']
                as List)
            .length,
        1,
      );

      final reserveRes = await http.post(
        baseUri.resolve('/api/library/seats/reserve'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'roomId': 14087,
          'seatNum': '015',
          'day': '2026-01-01',
          'startTime': '08:00',
          'endTime': '12:00',
        }),
      );
      expect(reserveRes.statusCode, 200);
      expect(
        ((jsonDecode(reserveRes.body) as Map)['data'] as Map)['success'],
        isTrue,
      );

      final booksRes = await http.get(
        baseUri.resolve('/api/library/books?keyword=计算机'),
      );
      expect(booksRes.statusCode, 200);
      expect(
        ((jsonDecode(booksRes.body) as Map)['data'] as Map)['totalCount'],
        1,
      );

      final bookDetailRes = await http.get(
        baseUri.resolve('/api/library/books/detail?detailParam=opac-1'),
      );
      expect(bookDetailRes.statusCode, 200);
      expect(
        ((jsonDecode(bookDetailRes.body) as Map)['data']
            as Map)['availableCount'],
        1,
      );
    });
  });
}
