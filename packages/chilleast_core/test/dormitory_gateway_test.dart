import 'dart:typed_data';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:test/test.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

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

ResponseBody _textBody(
  String body, {
  int statusCode = 200,
  Map<String, List<String>> headers = const {},
}) {
  return ResponseBody.fromString(
    body,
    statusCode,
    headers: {
      'content-type': ['text/html; charset=utf-8'],
      ...headers,
    },
  );
}

void main() {
  group('DormitoryParser', () {
    test('parses assigned dormitory HTML and ignores commented createRow', () {
      const html = '''
      <script>
        SFSchCalendar.curXn = "2025-2026";
        SFSchCalendar.curXq = "2";
        SFSchCalendar.curXqMc = "2025-2026学年第二学期";
        var ch = "4";
        // view.createRow("ssl", "宿舍楼", "未安排床位");
        /* view.createRow("fj", "房间", "000"); */
        view.createRow("ssl", "宿舍楼", "金岸1栋");
        view.createRow("dy", "单元", "2单元");
        view.createRow("lc", "楼层", "6层");
        view.createRow("fj", "房间", "629");
        view.createRow("ch", "床号", "4");
      </script>
      ''';

      final info = DormitoryParser.parseHtml(html);
      expect(info.isAssigned, isTrue);
      expect(info.building, '金岸1栋');
      expect(info.unit, '2单元');
      expect(info.floor, '6层');
      expect(info.room, '629');
      expect(info.bed, '4');
      expect(info.formattedRoom, '金岸1栋 2单元 629室');
      expect(info.formattedBed, '4号床');
      expect(info.fullAddress, '金岸1栋 2单元 629室 4号床');
      expect(info.academicYear, '2025-2026');
      expect(info.termCode, '2');
      expect(info.fields, hasLength(5));
    });

    test('parses unassigned dormitory HTML', () {
      const html = '''
      <script>
        view.createRow("ssl", "宿舍楼", "未安排床位");
        view.createRow("ch", "床号", "未安排床位");
      </script>
      ''';

      final info = DormitoryParser.parseHtml(html);
      expect(info.isAssigned, isFalse);
      expect(info.fullAddress, '未安排床位');
    });
  });

  group('DormitoryGatewayImpl', () {
    test('authenticates via OAuth redirects, fetches bed HTML, and caches it',
        () async {
      final visited = <String>[];
      var bedCalls = 0;

      final dio = Dio();
      dio.httpClientAdapter = _StubAdapter((options) async {
        final url = options.uri.toString();
        visited.add(url);

        if (url.contains('/wyDorm')) {
          bedCalls++;
          if (bedCalls == 1) {
            return _textBody('', statusCode: 302, headers: {
              'location': ['https://auth.chaoxing.com/login']
            });
          }
          return _textBody('''
            <script>
              view.createRow("ssl", "宿舍楼", "芷兰3栋");
              view.createRow("fj", "房间", "301");
              view.createRow("ch", "床号", "2");
            </script>
          ''');
        }
        if (url.contains('auth.chaoxing.com')) {
          return _textBody('', statusCode: 302, headers: {
            'location': ['http://gy.hunau.edu.cn/wap/main/welcome']
          });
        }
        if (url == 'https://gy.hunau.edu.cn/wap/main/welcome') {
          return _textBody('<html>welcome</html>');
        }
        return _textBody('not found', statusCode: 404);
      });

      final store = InMemoryKeyValueStore();
      final gateway = DormitoryGatewayImpl(dio: dio, keyValueStore: store);

      final info = await gateway.fetchDormitoryInfo();
      expect(info.isAssigned, isTrue);
      expect(info.building, '芷兰3栋');
      expect(info.room, '301');
      expect(info.bed, '2');
      expect(visited, contains('https://gy.hunau.edu.cn/wap/main/welcome'));

      final cached = await gateway.getCachedDormitoryInfo();
      expect(cached, isNotNull);
      expect(cached!.building, '芷兰3栋');

      await gateway.clearCache();
      expect(await gateway.getCachedDormitoryInfo(), isNull);
    });

    test('throws SessionExpiredException when OAuth returns passport2 login',
        () async {
      final dio = Dio();
      dio.httpClientAdapter = _StubAdapter((options) async {
        if (options.uri.toString().contains('/wyDorm')) {
          return _textBody('', statusCode: 302);
        }
        return _textBody('<html>passport2 login</html>', statusCode: 200);
      });

      final gateway = DormitoryGatewayImpl(
        dio: dio,
        keyValueStore: InMemoryKeyValueStore(),
      );

      await expectLater(
        () => gateway.fetchDormitoryInfo(),
        throwsA(isA<SessionExpiredException>()),
      );
    });
  });
}
