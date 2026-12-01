import 'dart:convert';
import 'dart:io';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:chilleast_server/chilleast_server.dart';
import 'package:http/http.dart' as http;
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:test/test.dart';

void main() {
  group('Local-only security guards', () {
    test('isLoopbackHost accepts only loopback addresses', () {
      expect(isLoopbackHost('127.0.0.1'), isTrue);
      expect(isLoopbackHost('localhost'), isTrue);
      expect(isLoopbackHost('LOCALHOST'), isTrue);
      expect(isLoopbackHost('::1'), isTrue);
      expect(isLoopbackHost('[::1]'), isTrue);

      expect(isLoopbackHost('0.0.0.0'), isFalse);
      expect(isLoopbackHost('192.168.1.10'), isFalse);
      expect(isLoopbackHost('example.com'), isFalse);
    });

    test('localTokenGuardMiddleware enforces token on /api/* except health',
        () async {
      final mockGateway = MockElectricityGateway();
      final handler = createCampusServerHandler(
        electricityGateway: mockGateway,
        localToken: 'secret-local-token',
      );
      final server = await shelf_io.serve(handler, '127.0.0.1', 0);
      final baseUri = Uri.parse('http://127.0.0.1:${server.port}');
      addTearDown(() => server.close(force: true));

      // /health and /api/health remain accessible without token
      final healthRes = await http.get(baseUri.resolve('/health'));
      expect(healthRes.statusCode, 200);

      final apiHealthRes = await http.get(baseUri.resolve('/api/health'));
      expect(apiHealthRes.statusCode, 200);
      final apiHealthData = (jsonDecode(apiHealthRes.body)
          as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      expect(apiHealthData['localOnly'], isTrue);
      expect(apiHealthData['tokenGuardEnabled'], isTrue);

      // Missing token -> 401
      final noTokenRes =
          await http.get(baseUri.resolve('/api/campus/electricity/areas'));
      expect(noTokenRes.statusCode, 401);
      final noTokenBody = jsonDecode(noTokenRes.body) as Map<String, dynamic>;
      expect(noTokenBody['ok'], isFalse);
      expect((noTokenBody['error'] as Map)['code'], 'unauthorized');

      // Wrong token -> 401
      final badTokenRes = await http.get(
        baseUri.resolve('/api/campus/electricity/areas'),
        headers: {'X-Local-Token': 'wrong-token'},
      );
      expect(badTokenRes.statusCode, 401);

      // Valid X-Local-Token -> 200
      final okXTokenRes = await http.get(
        baseUri.resolve('/api/campus/electricity/areas'),
        headers: {'X-Local-Token': 'secret-local-token'},
      );
      expect(okXTokenRes.statusCode, 200);

      // Valid Authorization: Bearer -> 200
      final okBearerRes = await http.get(
        baseUri.resolve('/api/campus/electricity/areas'),
        headers: {'Authorization': 'Bearer secret-local-token'},
      );
      expect(okBearerRes.statusCode, 200);
    });

    test('restrictCorsToLocalhost allows loopback origins and rejects others',
        () async {
      final mockGateway = MockElectricityGateway();
      final handler = createCampusServerHandler(
        electricityGateway: mockGateway,
        restrictCorsToLocalhost: true,
      );
      final server = await shelf_io.serve(handler, '127.0.0.1', 0);
      final baseUri = Uri.parse('http://127.0.0.1:${server.port}');
      addTearDown(() => server.close(force: true));

      final localOriginRes = await http.get(
        baseUri.resolve('/health'),
        headers: {'Origin': 'http://localhost:5173'},
      );
      expect(localOriginRes.statusCode, 200);
      expect(
        localOriginRes.headers['access-control-allow-origin'],
        'http://localhost:5173',
      );

      final remoteOriginRes = await http.get(
        baseUri.resolve('/health'),
        headers: {'Origin': 'https://evil.example.com'},
      );
      expect(remoteOriginRes.statusCode, 403);
      final remoteBody =
          jsonDecode(remoteOriginRes.body) as Map<String, dynamic>;
      expect((remoteBody['error'] as Map)['code'], 'origin_forbidden');
    });
  });

  group('/api/campus/electricity aligned routes', () {
    late HttpServer server;
    late Uri baseUri;

    setUp(() async {
      final handler = createCampusServerHandler(
        electricityGateway: MockElectricityGateway(),
      );
      server = await shelf_io.serve(handler, '127.0.0.1', 0);
      baseUri = Uri.parse('http://127.0.0.1:${server.port}');
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('GET /api/campus/electricity returns selection when params omitted',
        () async {
      final res = await http.get(baseUri.resolve('/api/campus/electricity'));
      expect(res.statusCode, 200);
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      expect(body['ok'], isTrue);
      final data = body['data'] as Map<String, dynamic>;
      expect(data['isSelection'], isTrue);
      expect(data['areas'], isList);
    });

    test('GET /api/campus/electricity returns balance when params provided',
        () async {
      final res = await http.get(
        baseUri.replace(
          path: '/api/campus/electricity',
          queryParameters: const {
            'area': '金岸公寓空调',
            'building': '金岸1栋',
            'room': '630',
          },
        ),
      );
      expect(res.statusCode, 200);
      final data = (jsonDecode(res.body) as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      expect(data['detail'], '金岸公寓空调-金岸1栋-630');
      expect(data['mertype'], 'rt');
    });

    test('POST /api/campus/electricity/preorder validates amount and succeeds',
        () async {
      final badAmountRes = await http.post(
        baseUri.resolve('/api/campus/electricity/preorder'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'areaName': '金岸公寓空调',
          'buildingName': '金岸1栋',
          'roomId': '630',
          'amount': 0,
        }),
      );
      expect(badAmountRes.statusCode, 400);
      expect(
        ((jsonDecode(badAmountRes.body) as Map)['error'] as Map)['code'],
        'invalid_amount',
      );

      final okRes = await http.post(
        baseUri.resolve('/api/campus/electricity/preorder'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'areaName': '金岸公寓空调',
          'buildingName': '金岸1栋',
          'roomId': '630',
          'amount': 50,
        }),
      );
      expect(okRes.statusCode, 200);
      final okData = (jsonDecode(okRes.body) as Map<String, dynamic>)['data']
          as Map<String, dynamic>;
      expect(okData['success'], isTrue);
      expect(okData['amount'], 50);
    });
  });
}
