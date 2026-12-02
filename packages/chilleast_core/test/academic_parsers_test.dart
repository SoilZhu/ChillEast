import 'package:chilleast_core/chilleast_core.dart';
import 'package:html/parser.dart' as html_parser;
import 'package:test/test.dart';

void main() {
  group('ScoreParser', () {
    test('parseSemesterList and parseScoreList parse YDJWXT payloads', () {
      final semesters = ScoreParser.parseSemesterList([
        {'semesterId': '2025-2026-1', 'semesterName': '2025-2026-1', 'isdqxq': '0'},
        {'semesterId': '2025-2026-2', 'semesterName': '2025-2026-2', 'isdqxq': '1'},
      ]);
      expect(semesters, hasLength(2));
      expect(semesters[0].isActive, isFalse);
      expect(semesters[1].id, '2025-2026-2');
      expect(semesters[1].isActive, isTrue);

      final scores = ScoreParser.parseScoreList([
        {
          'achievement': [
            {
              'courseName': '高等数学',
              'fraction': '92',
              'credit': '5.0',
              'examinationNature': '正常考试',
              'curriculumAttributes': '必修',
              'courseNature': '公共基础课',
              'kcbh': 'MATH101',
              'cj0708id': 'id-1',
            },
          ],
        },
      ]);
      expect(scores, hasLength(1));
      expect(scores.first.courseName, '高等数学');
      expect(scores.first.score, '92');
      expect(scores.first.credit, '5.0');
      expect(scores.first.courseCode, 'MATH101');
    });

    test('isAuthError detects expired codes and messages', () {
      expect(ScoreParser.isAuthError('401', null), isTrue);
      expect(ScoreParser.isAuthError('-1', null), isTrue);
      expect(ScoreParser.isAuthError('2', 'Token失效请重新登录'), isTrue);
      expect(ScoreParser.isAuthError('1', 'ok'), isFalse);
    });
  });

  group('ClassroomParser', () {
    test('parseInquiryOptionsHtml and parseClassroomsJson extract options and rooms', () {
      const html = '''
        <html><body>
          <div id="jxlCondition"><a href="#">十教</a><a href="#">十一教</a></div>
          <div id="jcCondition"><a href="#">01-02</a><a href="#">03-04</a></div>
          <div id="zcCondition"><a href="#">1</a><a href="#">2</a></div>
          <div id="weekCondition">
            <a data-value="1">星期一</a>
            <a data-value="2">星期二</a>
          </div>
        </body></html>
      ''';
      final options = ClassroomParser.parseInquiryOptionsHtml(html);
      expect(options.buildings, ['十教', '十一教']);
      expect(options.sections, ['01-02', '03-04']);
      expect(options.weeks, ['1', '2']);
      expect(options.days, [
        {'label': '星期一', 'value': '1'},
        {'label': '星期二', 'value': '2'},
      ]);

      final rooms = ClassroomParser.parseClassroomsJson({
        'data': [
          {'JSMC': '十教N201', 'ZWS': '120'},
          {'JSMC': '十教N202', 'ZWS': '80'},
        ],
      });
      expect(rooms, hasLength(2));
      expect(rooms[0].jsmc, '十教N201');
      expect(rooms[0].zws, '120');
    });
  });

  group('HomeworkParser', () {
    test('parseHomeworkListHtml classifies pending, completed, archived and transforms URL', () {
      final now = DateTime(2026, 4, 1, 10, 0);
      const html = '''
        <ul>
          <li onclick="goTask(this)" data="https://mooc1-api.chaoxing.com/mooc-ans/android/mtaskmsgspecial?taskrefId=111&courseId=222&clazzId=333&type=work">
            <div class="spanImg"><img src="/img/task-work.png" /></div>
            <div role="option">
              <p>第一次实验报告</p>
              <span class="status">未提交</span>
              <span>《数据结构》</span>
              <span>剩余2小时30分钟</span>
            </div>
          </li>
          <li onclick="goTask(this)" data="/work/2">
            <div class="spanImg"><img src="/img/task-work-gray.png" /></div>
            <div role="option">
              <p>已过期作业</p>
              <span class="status">未提交</span>
              <span>《操作系统》</span>
            </div>
          </li>
          <li onclick="goTask(this)" data="/work/3">
            <div class="spanImg"><img src="/img/task-work.png" /></div>
            <div role="option">
              <p>已完成作业</p>
              <span class="status">已完成</span>
              <span>《计算机网络》</span>
            </div>
          </li>
        </ul>
      ''';

      final items = HomeworkParser.parseHomeworkListHtml(
        html,
        studentId: '20230001',
        now: now,
      );
      expect(items, hasLength(3));

      expect(items[0].status, HomeworkStatus.pending);
      expect(items[0].courseName, '《数据结构》');
      expect(items[0].endTime, now.add(const Duration(minutes: 151)));
      expect(
        items[0].dataUrl,
        'https://mooc1-api.chaoxing.com/mooc-ans/work/phone/task-work?taskrefId=111&courseId=222&classId=333&ut=s',
      );

      expect(items[1].status, HomeworkStatus.archived);
      expect(items[2].status, HomeworkStatus.completed);
    });
  });

  group('NoticeParser', () {
    test('parseNoticeListJson and parseNoticeDetailJson parse Chaoxing notice payloads', () {
      final result = NoticeParser.parseNoticeListJson({
        'notices': {
          'lastGetId': 'cursor-2',
          'list': [
            {
              'idCode': 'n-1',
              'uuid': 'uuid-1',
              'content': '关于清明放假的通知\r\n请各位同学注意安全。',
              'createrName': '教务处',
              'insertTime': 1711929600000,
              'isread': 0,
              'count_all': '100',
              'count_read': 45,
            },
          ],
        },
      });
      expect(result.hasMore, isTrue);
      expect(result.nextLastValue, 'cursor-2');
      expect(result.messages, hasLength(1));
      expect(result.messages.first.title, '关于清明放假的通知');
      expect(result.messages.first.isRead, isFalse);
      expect(result.messages.first.hasRedDot, isTrue);
      expect(result.messages.first.countAll, 100);
      expect(result.messages.first.countRead, 45);

      final detail = NoticeParser.parseNoticeDetailJson({
        'status': true,
        'msg': {'title': '详情标题', 'content': '正文内容'},
      });
      expect(detail['title'], '详情标题');
    });
  });

  group('ExamParser & SemesterUtils', () {
    test('buildTaskExamUrl, parseExamListHtml, and parseExamDetailHtml work cleanly', () {
      expect(
        ExamParser.buildTaskExamUrl('/exam-ans/exam/task-exam?taskrefId=99#INNER'),
        'https://mooc1-api.chaoxing.com/exam-ans/exam/task-exam?taskrefId=99&ut=s#INNER',
      );

      const listHtml = '''
        <ul class="ks_list">
          <li data="/exam-ans/exam/task-exam?taskrefId=501" title="数据结构期末">
            <span class="ks_state">未开始</span>
          </li>
          <li data="/exam-ans/exam/task-exam?taskrefId=502" title="已考科目">
            <span class="ks_state">已完成</span>
          </li>
        </ul>
      ''';
      final items = ExamParser.parseExamListHtml(listHtml);
      expect(items, hasLength(2));
      expect(items[0]['id'], '501');
      expect(ExamParser.isPendingOrUnfinished(items[0]['status']!), isTrue);
      expect(ExamParser.isPendingOrUnfinished(items[1]['status']!), isFalse);

      const detailHtml = '''
        <div>
          <div id="dynamicNowTime">2099-01-01 00:00:00</div>
          <div id="watermark-wrapper" class="watermark-wrapper"></div>
          <div style="position:relative;z-index:100">
            <p>姓名：张三</p>
            <p>学号：20231234</p>
            <p>领取时间：2026-06-15 09:00</p>
            <p>提交时间：2026-06-15 11:00</p>
          </div>
        </div>
      ''';
      final detail = ExamParser.parseExamDetailHtml(detailHtml);
      expect(detail, isNotNull);
      expect(detail!.startTime, DateTime(2026, 6, 15, 9, 0));
      expect(detail.endTime, DateTime(2026, 6, 15, 11, 0));
      expect(detail.studentName, '张三');
      expect(detail.studentId, '20231234');
    });

    test('SemesterUtils.isCurrentSemester checks both firstWeekMonday and fallback ranges', () {
      expect(
        SemesterUtils.isCurrentSemester(
          DateTime(2026, 4, 15),
          firstWeekMonday: DateTime(2026, 3, 2),
        ),
        isTrue,
      );
      expect(
        SemesterUtils.isCurrentSemester(
          DateTime(2025, 10, 1),
          firstWeekMonday: DateTime(2026, 3, 2),
        ),
        isFalse,
      );
    });
  });

  group('LibraryBookParser', () {
    test('parseBooksFromHtml and parseBookDetailFromHtml parse search and holdings', () {
      const searchHtml = '''
        <html><body>
          <div class="num"><h1>共 25 条搜索结果</h1></div>
          <select id="pagenum"><option>1 / 2</option></select>
          <div class="list"><ul>
            <li>
              <input name="detailParam" value="dp-1" />
              <input name="mainKey" value="mk-1" />
              <div class="title"><span>深入理解计算机系统</span></div>
              <div class="detail">
                <p>作者：Randal E. Bryant</p>
                <p>出版社：机械工业出版社</p>
                <p>索书号：TP301/12</p>
                <p>ISBN：9787111544937</p>
                <p>出版时间：2016</p>
              </div>
            </li>
          </ul></div>
        </body></html>
      ''';

      final doc = html_parser.parse(searchHtml);
      expect(LibraryBookParser.parseTotalCount(doc), 25);
      expect(LibraryBookParser.parseTotalPages(doc, 25), 2);

      final books = LibraryBookParser.parseBooksFromDocument(doc);
      expect(books, hasLength(1));
      expect(books.first.title, '深入理解计算机系统');
      expect(books.first.author, 'Randal E. Bryant');
      expect(books.first.callNumber, 'TP301/12');
      expect(books.first.isbn, '9787111544937');
      expect(books.first.publisher, '机械工业出版社');

      const detailHtml = '''
        <html><body>
          <header><div class="tit"><h1>深入理解计算机系统 / Randal E. Bryant</h1></div></header>
          <div class="catalog">
            <p>题名/责任者：深入理解计算机系统 / Randal E. Bryant</p>
            <p>主题词/索书号：计算机系统 / TP301/12</p>
            <p>ISBN号/定价：9787111544937 / 139.00元</p>
          </div>
          <div class="tableLib"><div class="tableCon">
            <table>
              <tr><th>条码号</th><td>A00123</td></tr>
              <tr><th>状态</th><td>在库</td></tr>
              <tr><th>典藏地</th><td>自然科学书库</td></tr>
            </table>
          </div></div>
        </body></html>
      ''';
      final detail = LibraryBookParser.parseBookDetailFromHtml(
        detailHtml,
        defaultBook: books.first,
      );
      expect(detail.title, '深入理解计算机系统');
      expect(detail.availableCount, 1);
      expect(detail.totalCount, 1);
      expect(detail.holdings.first.barcode, 'A00123');
      expect(detail.holdings.first.isAvailable, isTrue);
    });
  });

  group('TimetableHtmlParser', () {
    test('parseTimetable extracts single and merged course blocks', () {
      const html = '''
        <html><body>
          <table id="timetable">
            <tr><th>节次</th><th>星期一</th></tr>
            <tr>
              <th>第一大节</th>
              <td>
                <div id="course1-1-1" class="kbcontent">
                  高等数学<br/>
                  <font title="教师">张教授</font>
                  <font title="周次(节次)">1-16(周)[01-02节]</font>
                  <font title="教室">十教N101</font>
                  ----------------------<br>
                  线性代数<br>
                  <font title="教师">李老师</font>
                  <font title="周次(节次)">2-8(周)[01-02节]</font>
                  <font title="教室">十一教S202</font>
                </div>
              </td>
            </tr>
          </table>
        </body></html>
      ''';

      final courses = TimetableHtmlParser.parseTimetable(html);
      expect(courses, hasLength(2));
      expect(courses[0].id, 'course1-1-1_block1');
      expect(courses[0].name, '高等数学');
      expect(courses[0].teacher, '张教授');
      expect(courses[0].classroom, '十教N101');
      expect(courses[0].weeks, '1-16(周)');
      expect(courses[0].periods, '01-02');
      expect(courses[0].dayOfWeek, 1);
      expect(courses[0].startPeriod, 1);
      expect(courses[0].endPeriod, 2);

      expect(courses[1].id, 'course1-1-1_block2');
      expect(courses[1].name, '线性代数');
      expect(courses[1].teacher, '李老师');
    });

    test('parseTimetable throws UpstreamChangedException when table is missing', () {
      expect(
        () => TimetableHtmlParser.parseTimetable('<html><body>empty</body></html>'),
        throwsA(isA<UpstreamChangedException>()),
      );
    });
  });
}
