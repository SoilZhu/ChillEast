import 'package:ChillEast/core/state/auth_state.dart';
import 'package:ChillEast/features/repairs/services/repair_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('references sends the repair area filter and keeps dorm buildings',
      () async {
    final requests = <RequestOptions>[];
    final dio = Dio();
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          requests.add(options);
          final method = options.data is Map
              ? options.data['method']?.toString() ?? ''
              : '';
          if (method == '/v2/login/isAuthenticated') {
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'jsonrpc': '2.0',
                  'id': '1',
                  'result': {'id': 'test-user'},
                },
              ),
            );
            return;
          }
          if (method == '/v2/cmdb/ci/page') {
            handler.resolve(
              Response(
                requestOptions: options,
                data: {
                  'jsonrpc': '2.0',
                  'id': '1',
                  'result': {
                    'data': [
                      {
                        'id': 'dorm-1',
                        'display_name': '芷兰1栋',
                        'quyu': 'xssszl',
                      },
                      {
                        'id': 'teach-4',
                        'display_name': '04第4教学楼',
                        'quyu': 'jxj',
                      },
                    ],
                  },
                },
              ),
            );
            return;
          }
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 404,
              data: {'error': {'message': 'not mocked'}},
            ),
          );
        },
      ),
    );

    final service = RepairService(
      const AuthState.authenticated(uid: 'test-user', username: 'test-user'),
      dio: dio,
    );

    final choices = await service.references(
      'building-type',
      areaCode: 'xssszl',
      areaLabel: '学生（公寓）宿舍-芷兰',
    );

    expect(choices.map((e) => e.label), ['芷兰1栋']);

    final pageRequest = requests.firstWhere(
      (r) =>
          r.data is Map &&
          (r.data as Map)['method'] == '/v2/cmdb/ci/page',
    );
    final params = (pageRequest.data as Map)['params'] as List;
    final pageParams = params[1] as Map<String, dynamic>;
    final filter = pageParams['filter'] as Map<String, dynamic>;
    final attribute = filter['attribute'] as Map<String, dynamic>;
    final conditions = (attribute['and'] as List)
        .map((e) => (e as Map<String, dynamic>)['simple'])
        .toList();
    expect(
      conditions.any((e) =>
          e['name'] == 'quyu' && e['value'] == 'xssszl'),
      isTrue,
    );
  });
}
