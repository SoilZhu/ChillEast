import 'dart:convert';
import 'dart:io';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:chilleast_server/chilleast_server.dart';
import 'package:http/http.dart' as http;
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:test/test.dart';

class _ThrowingElectricityGateway implements ElectricityGateway {
  _ThrowingElectricityGateway({required this.errorToThrow});

  Object errorToThrow;

  @override
  Future<List<ElectricityArea>> getAreas() => Future.error(errorToThrow);

  @override
  Future<List<ElectricityBuilding>> getBuildings(String areaName) =>
      Future.error(errorToThrow);

  @override
  Future<List<ElectricityRoom>> getRooms(
    String areaName,
    String buildingName,
  ) =>
      Future.error(errorToThrow);

  @override
  Future<ElectricityBalance> getBalance({
    required String areaName,
    required String buildingName,
    required String roomId,
    required String mertype,
    int? slot,
  }) =>
      Future.error(errorToThrow);

  @override
  Future<bool> recharge({
    required String areaName,
    required String buildingName,
    required String roomId,
    String? roomName,
    required String mertype,
    required double amount,
    int? slot,
  }) =>
      Future.error(errorToThrow);

  @override
  Future<SavedElectricityRoom?> getSavedRoom({int slot = 0}) async => null;

  @override
  Future<List<SavedElectricityRoom?>> getSavedRooms({int maxSlots = 2}) async =>
      List<SavedElectricityRoom?>.filled(maxSlots, null);

  @override
  Future<void> saveSavedRoom(SavedElectricityRoom room, {int slot = 0}) async {}

  @override
  Future<void> clearSavedRoom({int slot = 0}) async {}

  @override
  Future<void> clearAllSavedRooms({int maxSlots = 2}) async {}

  @override
  Future<ElectricityBalance?> getSavedBalance({int slot = 0}) async => null;

  @override
  Future<List<ElectricityBalance?>> getSavedBalances({int maxSlots = 2}) async =>
      List<ElectricityBalance?>.filled(maxSlots, null);

  @override
  Future<void> saveSavedBalance(
    ElectricityBalance info, {
    int slot = 0,
  }) async {}

  @override
  Future<void> clearSavedBalance({int slot = 0}) async {}
}

void main() {
  group('chilleast_server HTTP integration', () {
    late HttpServer server;
    late Uri baseUri;
    late MockElectricityGateway mockGateway;

    setUp(() async {
      mockGateway = MockElectricityGateway();
      final handler = createCampusServerHandler(
        electricityGateway: mockGateway,
      );
      server = await shelf_io.serve(handler, '127.0.0.1', 0);
      baseUri = Uri.parse('http://127.0.0.1:${server.port}');
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('GET /health returns ok status and JSON + CORS headers', () async {
      final response = await http.get(baseUri.resolve('/health'));

      expect(response.statusCode, 200);
      expect(response.headers['content-type'], contains('application/json'));
      expect(response.headers['access-control-allow-origin'], '*');
      expect(response.headers['access-control-allow-methods'], contains('GET'));

      final body = jsonDecode(response.body) as Map<String, dynamic>;
      expect(body, <String, dynamic>{
        'ok': true,
        'data': <String, dynamic>{
          'status': 'ok',
          'service': 'chilleast_server',
        },
      });
    });

    test('OPTIONS preflight returns 200 with CORS headers', () async {
      final request = http.Request(
        'OPTIONS',
        baseUri.resolve('/api/v1/electricity/areas'),
      );
      final streamed = await request.send();
      final response = await http.Response.fromStream(streamed);

      expect(response.statusCode, 200);
      expect(response.headers['access-control-allow-origin'], '*');
      expect(
        response.headers['access-control-allow-headers'],
        contains('Content-Type'),
      );
    });

    test('GET /api/v1/electricity works out-of-the-box via fallback and slot',
        () async {
      final defaultRes = await http.get(baseUri.resolve('/api/v1/electricity'));
      expect(defaultRes.statusCode, 200);
      final defaultJson = jsonDecode(defaultRes.body) as Map<String, dynamic>;
      expect(defaultJson['ok'], isTrue);
      final defaultData = defaultJson['data'] as Map<String, dynamic>;
      expect(defaultData['areaId'], '金岸公寓空调');
      expect(defaultData['buildingId'], '金岸1栋');
      expect(defaultData['roomName'], '302');
      expect(ElectricityBalance.fromJson(defaultData).elestatus, 1);

      // Save a custom room in slot 2 (index 1) and query ?slot=2
      await mockGateway.saveSavedRoom(
        const SavedElectricityRoom(
          areaName: '东湖公寓照明',
          buildingName: '东湖公寓1栋',
          roomId: '405',
          roomName: '405',
          mertype: 'rt',
        ),
        slot: 1,
      );

      final slotRes =
          await http.get(baseUri.resolve('/api/v1/electricity?slot=2'));
      expect(slotRes.statusCode, 200);
      final slotJson = jsonDecode(slotRes.body) as Map<String, dynamic>;
      final slotData = slotJson['data'] as Map<String, dynamic>;
      expect(slotData['areaId'], '东湖公寓照明');
      expect(slotData['buildingId'], '东湖公寓1栋');
      expect(slotData['roomId'], '405');
      expect(slotData['mertype'], 'rt');
      expect(slotData['slot'], 2);

      // Explicit query params on /api/v1/electricity
      final explicitRes = await http.get(
        baseUri.replace(
          path: '/api/v1/electricity',
          queryParameters: <String, String>{
            'areaId': '金岸公寓空调',
            'buildingId': '金岸1栋',
            'floorId': '6',
            'roomId': '630',
          },
        ),
      );
      expect(explicitRes.statusCode, 200);
      final explicitData = (jsonDecode(explicitRes.body)
          as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      expect(explicitData['roomId'], '630');
      expect(explicitData['mertype'], 'rt');
    });

    test('GET /areas, /buildings, /floors, /rooms, /balance roundtrip cleanly',
        () async {
      final areasRes =
          await http.get(baseUri.resolve('/api/v1/electricity/areas'));
      expect(areasRes.statusCode, 200);
      final areasBody = jsonDecode(areasRes.body) as Map<String, dynamic>;
      expect(areasBody['ok'], isTrue);
      final areas = (areasBody['data'] as List<dynamic>)
          .map((e) => ElectricityArea.fromJson(e as Map<String, dynamic>))
          .toList();
      expect(areas.map((a) => a.name), contains('金岸公寓空调'));

      final buildingsRes = await http.get(
        baseUri.replace(
          path: '/api/v1/electricity/buildings',
          queryParameters: const {'areaId': '金岸公寓空调'},
        ),
      );
      expect(buildingsRes.statusCode, 200);
      final buildings = ((jsonDecode(buildingsRes.body)
              as Map<String, dynamic>)['data'] as List<dynamic>)
          .map((e) => ElectricityBuilding.fromJson(e as Map<String, dynamic>))
          .toList();
      expect(buildings.map((b) => b.name), ['金岸1栋', '金岸2栋']);

      final floorsRes = await http.get(
        baseUri.replace(
          path: '/api/v1/electricity/floors',
          queryParameters: const {
            'areaId': '金岸公寓空调',
            'buildingId': '金岸1栋',
          },
        ),
      );
      expect(floorsRes.statusCode, 200);
      final floors = ((jsonDecode(floorsRes.body)
              as Map<String, dynamic>)['data'] as List<dynamic>)
          .map((e) => ElectricityFloor.fromJson(e as Map<String, dynamic>))
          .toList();
      expect(floors.map((f) => f.id), ['3', '6']);
      expect(floors.map((f) => f.name), ['3楼', '6楼']);

      final roomsRes = await http.get(
        baseUri.replace(
          path: '/api/v1/electricity/rooms',
          queryParameters: const {
            'areaId': '金岸公寓空调',
            'buildingId': '金岸1栋',
            'floorId': '6',
          },
        ),
      );
      expect(roomsRes.statusCode, 200);
      final rooms = ((jsonDecode(roomsRes.body)
              as Map<String, dynamic>)['data'] as List<dynamic>)
          .map((e) => ElectricityRoom.fromJson(e as Map<String, dynamic>))
          .toList();
      expect(rooms.map((r) => r.name), ['629', '630']);

      final balanceRes = await http.get(
        baseUri.replace(
          path: '/api/v1/electricity/balance',
          queryParameters: const {
            'areaId': '金岸公寓空调',
            'buildingId': '金岸1栋',
            'floorId': '6',
            'roomId': '630',
          },
        ),
      );
      expect(balanceRes.statusCode, 200);
      final balanceData = (jsonDecode(balanceRes.body)
          as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      final parsedBalance = ElectricityBalance.fromJson(balanceData);
      expect(double.parse(parsedBalance.balance), greaterThan(0));
      expect(parsedBalance.detail, '金岸公寓空调-金岸1栋-630');
      expect(balanceData['mertype'], 'rt');
      expect(balanceData['floorId'], '6');
    });

    test('validates required query parameters and unknown routes with 400/404',
        () async {
      final missingArea =
          await http.get(baseUri.resolve('/api/v1/electricity/buildings'));
      expect(missingArea.statusCode, 400);
      expect(missingArea.headers['access-control-allow-origin'], '*');
      final missingBody = jsonDecode(missingArea.body) as Map<String, dynamic>;
      expect(missingBody['ok'], isFalse);
      expect((missingBody['error'] as Map)['code'], 'bad_request');

      final badSlot =
          await http.get(baseUri.resolve('/api/v1/electricity?slot=9'));
      expect(badSlot.statusCode, 400);
      expect((jsonDecode(badSlot.body) as Map)['ok'], isFalse);

      final missingBalanceParams = await http.get(
        baseUri.resolve('/api/v1/electricity/balance?areaId=金岸公寓空调'),
      );
      expect(missingBalanceParams.statusCode, 400);

      final notFound = await http.get(baseUri.resolve('/api/v1/unknown'));
      expect(notFound.statusCode, 404);
      expect(notFound.headers['access-control-allow-origin'], '*');
      final notFoundBody = jsonDecode(notFound.body) as Map<String, dynamic>;
      expect(notFoundBody['ok'], isFalse);
      expect((notFoundBody['error'] as Map)['code'], 'not_found');
    });
  });

  group('CampusException to HTTP status mapping', () {
    late _ThrowingElectricityGateway throwingGateway;
    late HttpServer server;
    late Uri baseUri;

    setUp(() async {
      throwingGateway = _ThrowingElectricityGateway(
        errorToThrow: const CampusException('initial'),
      );
      server = await shelf_io.serve(
        createCampusServerHandler(electricityGateway: throwingGateway),
        '127.0.0.1',
        0,
      );
      baseUri = Uri.parse('http://127.0.0.1:${server.port}');
    });

    tearDown(() async {
      await server.close(force: true);
    });

    Future<Map<String, dynamic>> expectMappedError(
      Object error, {
      required int expectedStatus,
      required String expectedCode,
    }) async {
      throwingGateway.errorToThrow = error;
      final res = await http.get(baseUri.resolve('/api/v1/electricity/areas'));
      expect(res.statusCode, expectedStatus);
      expect(res.headers['content-type'], contains('application/json'));
      expect(res.headers['access-control-allow-origin'], '*');

      final body = jsonDecode(res.body) as Map<String, dynamic>;
      expect(body['ok'], isFalse);
      final err = body['error'] as Map<String, dynamic>;
      expect(err['code'], expectedCode);
      expect(err['message'], isNotEmpty);
      return err;
    }

    test('maps SessionExpiredException to 401', () async {
      final err = await expectMappedError(
        const SessionExpiredException('openid expired'),
        expectedStatus: 401,
        expectedCode: 'session_expired',
      );
      expect(err['message'], 'openid expired');
    });

    test('maps AuthorizationException to 403', () async {
      final err = await expectMappedError(
        const AuthorizationException('missing openid', 'NO_OPENID'),
        expectedStatus: 403,
        expectedCode: 'NO_OPENID',
      );
      expect(err['message'], 'missing openid');
    });

    test('maps UpstreamChangedException and NetworkFailureException to 502',
        () async {
      await expectMappedError(
        const UpstreamChangedException('unexpected html payload'),
        expectedStatus: 502,
        expectedCode: 'upstream_changed',
      );
      await expectMappedError(
        const NetworkFailureException('connection timeout'),
        expectedStatus: 502,
        expectedCode: 'network_failure',
      );
    });

    test('maps base CampusException to 400 and unexpected errors to 500',
        () async {
      await expectMappedError(
        const CampusException('invalid campus request', code: 'invalid_input'),
        expectedStatus: 400,
        expectedCode: 'invalid_input',
      );
      await expectMappedError(
        StateError('boom'),
        expectedStatus: 500,
        expectedCode: 'internal_error',
      );
    });
  });
}
