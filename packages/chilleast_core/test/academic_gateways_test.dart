import 'dart:convert';
import 'dart:typed_data';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:test/test.dart';

typedef RequestHandler = Future<ResponseBody> Function(RequestOptions options);

class _MockAdapter implements HttpClientAdapter {
  _MockAdapter(this.handler);

  final RequestHandler handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

class _FakeYdjwxtTokenDelegate implements YdjwxtTokenDelegate {
  int callCount = 0;
  bool lastForceRefresh = false;
  String token = 'token-1';

  @override
  Future<String> getToken({bool forceRefresh = false}) async {
    callCount++;
    lastForceRefresh = forceRefresh;
    if (forceRefresh) {
      token = 'token-refreshed';
    }
    return token;
  }
}

ResponseBody _jsonBody(Object data, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(data),
    statusCode,
    headers: {
      Headers.contentTypeHeader: ['application/json; charset=utf-8'],
    },
  );
}

ResponseBody _htmlBody(String html, {int statusCode = 200}) {
  return ResponseBody.fromString(
    html,
    statusCode,
    headers: {
      Headers.contentTypeHeader: ['text/html; charset=utf-8'],
    },
  );
}

void main() {
  group('TimetableGatewayImpl', () {
    test('fetchSemesterTimetable fetches all weeks and merges courses', () async {
      final tokenDelegate = _FakeYdjwxtTokenDelegate();
      final requestedWeeks = <String?>[];
      final dio = Dio()
        ..httpClientAdapter = _MockAdapter((options) async {
          final week = options.uri.queryParameters['week'];
          requestedWeeks.add(week);
          expect(options.headers['token'], 'token-1');
          return _jsonBody({
            'data': [
              {
                'date': [
                  {'xqid': '1', 'mxrq': '2026-03-02', 'zc': '1'},
                ],
                'courses': week == '1' || week == '2'
                    ? [
                        {
                          'jx0408id': 'c-1',
                          'courseName': '编译原理',
                          'teacherName': '李老师',
                          'classroomName': '十教N101',
                          'weekDay': '1',
                          'classTime': '10102',
                          'classWeek': '1-2周',
                        },
                      ]
                    : [],
              },
            ],
          });
        });

      final gateway = TimetableGatewayImpl(
        dio: dio,
        tokenDelegate: tokenDelegate,
      );

      final result = await gateway.fetchSemesterTimetable(maxWeeks: 3);
      expect(result.firstWeekMonday, DateTime(2026, 3, 2));
      expect(result.weeksFetched, 3);
      expect(result.courses, hasLength(1));
      expect(result.courses.first.name, '编译原理');
      expect(requestedWeeks, ['1', '1', '2', '3']);
    });
  });

  group('ScoreGatewayImpl', () {
    test('fetchSemesterList and fetchScores retry once on expired token', () async {
      final tokenDelegate = _FakeYdjwxtTokenDelegate();
      final dio = Dio()
        ..httpClientAdapter = _MockAdapter((options) async {
          final token = options.headers['token'];
          if (token == 'token-1') {
            return _jsonBody({'code': '-1', 'Msg': 'token失效'});
          }
          if (options.path.endsWith('/semesterList')) {
            return _jsonBody({
              'code': '1',
              'data': [
                {'semesterId': '2025-2026-2', 'semesterName': '2025-2026-2', 'isdqxq': '1'},
              ],
            });
          }
          return _jsonBody({
            'code': '1',
            'data': [
              {
                'achievement': [
                  {'courseName': '软件工程', 'fraction': '95', 'credit': '3.0'},
                ],
              },
            ],
          });
        });

      final gateway = ScoreGatewayImpl(dio: dio, tokenDelegate: tokenDelegate);
      final semesters = await gateway.fetchSemesterList();
      expect(tokenDelegate.lastForceRefresh, isTrue);
      expect(semesters.single.id, '2025-2026-2');

      final scores = await gateway.fetchScores(semester: '2025-2026-2');
      expect(scores.single.courseName, '软件工程');
      expect(scores.single.score, '95');
    });
  });

  group('ExamGatewayImpl', () {
    test('fetchExams filters pending exams and resolves details', () async {
      final dio = Dio()
        ..httpClientAdapter = _MockAdapter((options) async {
          if (options.path.contains('/examcode')) {
            return _htmlBody('''
              <ul class="ks_list">
                <li data="/exam-ans/exam/task-exam?taskrefId=777" title="数据库考试">
                  <span class="ks_state">未开始</span>
                </li>
                <li data="/exam-ans/exam/task-exam?taskrefId=778" title="已完成考试">
                  <span class="ks_state">已完成</span>
                </li>
              </ul>
            ''');
          }
          return _htmlBody('''
            <div id="watermark-wrapper"></div>
            <div style="position:relative;z-index:100">
              <p>姓名：王五</p>
              <p>领取时间：2026-12-20 08:30</p>
              <p>提交时间：2026-12-20 10:30</p>
            </div>
          ''');
        });

      final gateway = ExamGatewayImpl(
        dio: dio,
        detailRequestDelay: Duration.zero,
      );
      final exams = await gateway.fetchExams(now: DateTime(2026, 12, 1));
      expect(exams, hasLength(1));
      expect(exams.first.id, '777');
      expect(exams.first.title, '数据库考试');
      expect(exams.first.startTime, DateTime(2026, 12, 20, 8, 30));
      expect(exams.first.studentName, '王五');
    });
  });

  group('ClassroomGatewayImpl & HomeworkGatewayImpl & NoticeGatewayImpl', () {
    test('ClassroomGatewayImpl fetches options and queries rooms', () async {
      final dio = Dio()
        ..httpClientAdapter = _MockAdapter((options) async {
          if (options.path.contains('kxClassRoomIndex')) {
            return _htmlBody('<div id="jxlCondition"><a>十教</a></div>');
          }
          expect(options.queryParameters['jxl'], '十教');
          expect(options.queryParameters['week'], '1');
          expect(options.queryParameters['zc'], '5');
          return _jsonBody({
            'data': [
              {'JSMC': '十教S301', 'ZWS': '60'},
            ],
          });
        });

      final gateway = ClassroomGatewayImpl(dio: dio);
      final options = await gateway.fetchOptions();
      expect(options.buildings, ['十教']);
      final rooms = await gateway.queryClassrooms(
        building: '十教',
        week: '5',
        jc: '01-02',
        day: '1',
      );
      expect(rooms.single.jsmc, '十教S301');
    });

    test('HomeworkGatewayImpl fetches and parses HTML', () async {
      final dio = Dio()
        ..httpClientAdapter = _MockAdapter((options) async {
          return _htmlBody('''
            <ul>
              <li onclick="goTask(this)" data="/task?id=1">
                <div class="spanImg"><img src="task-work.png" /></div>
                <div role="option">
                  <p>实验一</p>
                  <span class="status">未提交</span>
                  <span>《算法设计》</span>
                  <span>剩余30分钟</span>
                </div>
              </li>
            </ul>
          ''');
        });

      final gateway = HomeworkGatewayImpl(dio: dio);
      final list = await gateway.fetchHomeworkList(
        studentId: 's1',
        now: DateTime(2026, 4, 1, 8, 0),
      );
      expect(list.single.title, '实验一');
      expect(list.single.status, HomeworkStatus.pending);
    });

    test('NoticeGatewayImpl fetches list, detail, and maps 401 to SessionExpiredException', () async {
      var return401 = false;
      final dio = Dio()
        ..httpClientAdapter = _MockAdapter((options) async {
          if (return401) {
            return _jsonBody({'error': 'unauthorized'}, statusCode: 401);
          }
          if (options.path.contains('getNoticeList')) {
            return _jsonBody({
              'notices': {
                'lastGetId': 'next-1',
                'list': [
                  {
                    'idCode': '1',
                    'uuid': 'u-1',
                    'content': '通知标题\r\n正文',
                    'createrName': '学院',
                    'insertTime': 1711929600000,
                    'isread': 1,
                    'count_all': 10,
                    'count_read': 9,
                  },
                ],
              },
            });
          }
          return _jsonBody({
            'status': true,
            'msg': {'content': '详细正文'},
          });
        });

      final gateway = NoticeGatewayImpl(dio: dio);
      final list = await gateway.fetchMessageList();
      expect(list.messages.single.uuid, 'u-1');
      final detail = await gateway.fetchNoticeDetail('u-1');
      expect(detail['content'], '详细正文');

      return401 = true;
      expect(
        () => gateway.fetchMessageList(),
        throwsA(isA<SessionExpiredException>()),
      );
    });
  });

  group('LibraryGatewayImpl & LibraryBookGatewayImpl', () {
    test('LibraryGatewayImpl seeds session once and submits signed reservation', () async {
      var seedCalls = 0;
      String? capturedEnc;
      final dio = Dio()
        ..httpClientAdapter = _MockAdapter((options) async {
          if (options.path.contains('/front/third/apps/seat/index')) {
            seedCalls++;
            return _htmlBody('<html>ok</html>');
          }
          if (options.path.contains('/front/third/apps/seat/select')) {
            return _htmlBody('<input id="submit_enc" value="secret-enc" />');
          }
          if (options.path.contains('/data/apps/seat/submit')) {
            final body = options.data as Map;
            capturedEnc = body['enc']?.toString();
            return _jsonBody({
              'success': true,
              'data': {
                'seatReserve': {
                  'id': 9001,
                  'roomId': 12,
                  'deptId': 33430,
                  'seatNum': '001',
                  'status': 0,
                  'startTime': 1711929600000,
                  'endTime': 1711936800000,
                },
              },
            });
          }
          if (options.path.contains('/data/apps/seat/cancel')) {
            return _jsonBody({'success': true});
          }
          return _jsonBody({'success': true, 'data': {}});
        });

      final gateway = LibraryGatewayImpl(dio: dio);
      final reserve = await gateway.submitReservation(
        roomId: 12,
        seatNum: '001',
        day: '2026-04-01',
        startTime: '08:00',
        endTime: '10:00',
      );
      expect(seedCalls, 1);
      expect(reserve.id, 9001);
      expect(capturedEnc, isNotNull);
      expect(capturedEnc!.length, 32);

      final cancelled = await gateway.cancelReservation(9001);
      expect(cancelled, isTrue);
      expect(seedCalls, 1);
    });

    test('LibraryBookGatewayImpl paginates search and fetches book detail', () async {
      final dio = Dio()
        ..httpClientAdapter = _MockAdapter((options) async {
          if (options.path.contains('/search/searchList')) {
            final page = options.queryParameters['pageIndex']?.toString() ?? '1';
            return _htmlBody('''
              <html><body>
                <div class="num"><h1>共 21 条搜索结果</h1></div>
                <select id="pagenum"><option>1 / 2</option></select>
                <div class="list"><ul>
                  <li>
                    <input name="detailParam" value="dp-$page" />
                    <div class="title"><span>Book $page</span></div>
                  </li>
                </ul></div>
              </body></html>
            ''');
          }
          return _htmlBody('''
            <div class="catalog"><p>题名/责任者：Book 1 / Author A</p></div>
            <div class="tableLib"><div class="tableCon">
              <table><tr><th>条码号</th><td>B100</td></tr><tr><th>状态</th><td>在库</td></tr></table>
            </div></div>
          ''');
        });

      final gateway = LibraryBookGatewayImpl(dio: dio);
      final searchResult = await gateway.searchBooks(keyword: 'Dart');
      expect(searchResult.totalCount, 21);
      expect(searchResult.totalPages, 2);
      expect(searchResult.books.map((b) => b.title), ['Book 1', 'Book 2']);

      final detail = await gateway.fetchBookDetail(searchResult.books.first);
      expect(detail.author, 'Author A');
      expect(detail.holdings.single.barcode, 'B100');
    });
  });
}
