import 'dart:convert';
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

ResponseBody _json(dynamic body, {int statusCode = 200}) =>
    ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        'content-type': ['application/json; charset=utf-8'],
      },
    );

void main() {
  group('LeaveGatewayImpl', () {
    test('retries once on 302 redirect and handles all leave endpoints',
        () async {
      var reloginCount = 0;
      var typesCalls = 0;
      dynamic lastSubmitData;

      final dio = Dio();
      dio.httpClientAdapter = _StubAdapter((options) async {
        final path = options.uri.path;
        if (path == '/content/json/selects') {
          typesCalls++;
          if (typesCalls == 1) {
            return ResponseBody.fromString('', 302, headers: {
              'location': ['https://sso.hunau.edu.cn/cas/login']
            });
          }
          return _json([
            {'id': '01', 'text': '事假'},
            {'id': '02', 'text': '病假'},
          ]);
        }
        if (path == '/content/json/selects/wap/ssx') {
          return _json([
            {
              'id': '430000',
              'text': '湖南省',
              'children': [
                {'id': '430100', 'text': '长沙市', 'children': []},
              ],
            },
          ]);
        }
        if (path == '/content/student/leave/calculate') {
          return _json({'day': 2, 'hour': 4});
        }
        if (path == '/content/tabledata/student/leave/apply_stu') {
          return _json({
            'aaData': [
              {
                'ID': 'leave1',
                'LXMC': '事假',
                'KSSJ': '2026-12-01 08:00',
                'JSSJ': '2026-12-03 12:00',
                'TS': 2,
                'HOUR': 4,
                'QJSY': '回家',
                'SHZT': '0',
              },
            ],
          });
        }
        if (path == '/content/student/leave/apply_stu/leave1') {
          return _json({'ID': 'leave1', 'QJSY': '回家'});
        }
        if (path == '/content/student/leave/apply_stu') {
          lastSubmitData = options.data;
          return _json({'result': true});
        }
        if (path == '/content/student/leave/apply_stu/del') {
          return ResponseBody.fromString('true', 200);
        }
        return ResponseBody.fromString('not found', 404);
      });

      final gateway = LeaveGatewayImpl(
        dio: dio,
        xgxtRelogin: () async {
          reloginCount++;
        },
      );

      final types = await gateway.fetchTypes();
      expect(reloginCount, 1);
      expect(types, hasLength(2));
      expect(types.first.name, '事假');

      final regions = await gateway.fetchRegions();
      expect(regions.first.children.first.name, '长沙市');

      final duration =
          await gateway.calculate('2026-12-01 08:00', '2026-12-03 12:00');
      expect(duration.days, 2);
      expect(duration.hours, 4);

      final list = await gateway.fetchList();
      expect(list, hasLength(1));
      expect(list.first.canDelete, isTrue);

      final detail = await gateway.fetchRecord('leave1');
      expect(detail['QJSY'], '回家');

      await gateway.submit(
        fields: {'qjsy': '事假'},
        attachmentBytes: [1, 2, 3],
        attachmentFilename: 'proof.png',
      );
      expect(lastSubmitData, isA<FormData>());

      await gateway.delete('leave1');
    });
  });

  group('QuestionnaireGatewayImpl', () {
    test('fetches list/detail and submits multi-choice repeated keys',
        () async {
      String? submittedForm;

      final dio = Dio();
      dio.httpClientAdapter = _StubAdapter((options) async {
        final path = options.uri.path;
        if (path == '/content/tabledata/fwk/wjdc/stu/xs_wjdc') {
          return _json({
            'aaData': [
              {
                'DM': 'q1',
                'MC': '满意度调查',
                'KSSJ': '2026-12-01 00:00:00',
                'JSSJ': '2026-12-31 23:59:59',
                'TASK_TIME_M': 'tm1',
                'ZT': '0',
              },
            ],
          });
        }
        if (path == '/content/json/fwk/wjdc/stu/ks_sj/sjvo') {
          return _json({
            'dm': 'q1',
            'mc': '满意度调查',
            'jgM': 'jg123',
            'canSubmit': '1',
            'stList': [
              {
                'dm': 'st1',
                'stmc': '喜欢的课程',
                'stType': '2',
                'btInd': '1',
                'stxxList': [
                  {'dm': 'opt1', 'mc': '高数'},
                  {'dm': 'opt2', 'mc': '英语'},
                ],
              },
              {
                'dm': 'st2',
                'stmc': '建议',
                'stType': '4',
                'txType': '1',
              },
            ],
          });
        }
        if (path == '/content/fwk/wjdc/stu/ks_sj/submit') {
          submittedForm = options.data?.toString();
          return _json({'result': true});
        }
        return ResponseBody.fromString('not found', 404);
      });

      final gateway = QuestionnaireGatewayImpl(dio: dio);

      final items = await gateway.fetchList();
      expect(items, hasLength(1));
      expect(items.first.isSubmitted, isFalse);

      final detail = await gateway.fetchDetail(items.first);
      expect(detail.questions, hasLength(2));
      expect(detail.questions.first.isMultiChoice, isTrue);

      await gateway.submit(
        detail: detail,
        answers: {
          'st1': ['opt1', 'opt2'],
          'st2': '很好',
        },
      );

      expect(submittedForm, contains('st1=opt1&st1=opt2'));
      expect(submittedForm, contains('ks_jgdm=jg123'));
    });
  });
}
