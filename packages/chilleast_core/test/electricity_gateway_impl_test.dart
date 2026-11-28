import 'dart:convert';
import 'dart:typed_data';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:test/test.dart';

typedef MockResponder = ResponseBody Function(
  RequestOptions options,
  Map<String, dynamic>? decryptedPayload,
);

class _MockHttpAdapter implements HttpClientAdapter {
  _MockHttpAdapter(this._responder);

  final MockResponder _responder;
  final List<({String path, Map<String, dynamic> query, Map<String, dynamic>? payload})>
      requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    Map<String, dynamic>? decryptedPayload;
    if (options.data is Map && (options.data as Map).containsKey('datajson')) {
      final cipher = (options.data as Map)['datajson'].toString();
      final decoded = DkywCrypto.decryptPayload(cipher);
      if (decoded is Map) {
        decryptedPayload = Map<String, dynamic>.from(decoded);
      }
    }
    requests.add((
      path: options.uri.path,
      query: Map<String, dynamic>.from(options.queryParameters),
      payload: decryptedPayload,
    ));
    return _responder(options, decryptedPayload);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _encryptedJsonResponse(dynamic body, {int statusCode = 200}) {
  final cipher = DkywCrypto.encryptPayload(body);
  return ResponseBody.fromString(
    jsonEncode({'datajson': cipher}),
    statusCode,
    headers: {
      Headers.contentTypeHeader: ['application/json; charset=utf-8'],
    },
  );
}

ResponseBody _htmlEscapedEncryptedResponse(dynamic body) {
  final cipher = DkywCrypto.encryptPayload(body);
  final raw = '"{&quot;datajson&quot;:&quot;$cipher&quot;}"';
  return ResponseBody.fromString(
    raw,
    200,
    headers: {
      Headers.contentTypeHeader: ['text/html; charset=utf-8'],
    },
  );
}

class _FakeSessionDelegate extends ElectricitySessionDelegate {
  _FakeSessionDelegate({
    this.initialOpenId = 'openid_initial',
    this.initialIdSerial = '20230001',
  });

  String? _openid;
  final String? initialOpenId;
  final String? initialIdSerial;
  int ensureCalls = 0;
  int forcedCalls = 0;

  @override
  String? get openid => _openid;

  @override
  String? get idserial => initialIdSerial;

  @override
  Future<String?> ensureAuthenticated({bool force = false}) async {
    ensureCalls++;
    if (force) forcedCalls++;
    _openid = force ? 'openid_refreshed' : initialOpenId;
    return _openid;
  }
}

void main() {
  group('ElectricityGatewayImpl', () {
    test('getAreas, getBuildings, getRooms send encrypted payloads and parse',
        () async {
      final adapter = _MockHttpAdapter((options, payload) {
        switch (options.uri.path) {
          case '/elepay/openElePay':
            return ResponseBody.fromString('ok', 200);
          case '/channel/getXiaoQuList':
            expect(payload, {'factorycode': 'E013'});
            return _encryptedJsonResponse({
              'success': true,
              'resultData': {
                'schoolList': [
                  {'xiaoqu': '金岸公寓空调'},
                  {'xiaoqu': '东湖公寓照明'},
                ],
              },
            });
          case '/channel/queryBuildingList':
            expect(payload, {'factorycode': 'E013', 'schoolid': '金岸公寓空调'});
            return _encryptedJsonResponse({
              'success': true,
              'resultData': {
                'buildingList': [
                  {'buildingid': '金岸1栋', 'buildingname': '金岸1栋'},
                ],
              },
            });
          case '/channel/queryRoomList':
            expect(payload, {
              'factorycode': 'E013',
              'schoolid': '金岸公寓空调',
              'buildingid': '金岸1栋',
            });
            return _encryptedJsonResponse({
              'success': true,
              'resultData': {
                'roomList': [
                  {
                    'roomid': '81E3C6EE733048798CC518A0FAE33A03',
                    'roomname': '302',
                    'mertype': 'yk',
                  },
                ],
              },
            });
          default:
            fail('Unexpected path: ${options.uri.path}');
        }
      });

      final dio = Dio()..httpClientAdapter = adapter;
      final session = _FakeSessionDelegate();
      final kv = InMemoryKeyValueStore();
      final gateway = ElectricityGatewayImpl(
        dio: dio,
        sessionDelegate: session,
        keyValueStore: kv,
      );

      final areas = await gateway.getAreas();
      expect(areas.map((a) => a.name), ['金岸公寓空调', '东湖公寓照明']);

      final buildings = await gateway.getBuildings('金岸公寓空调');
      expect(buildings, [const ElectricityBuilding(id: '金岸1栋', name: '金岸1栋')]);

      final rooms = await gateway.getRooms('金岸公寓空调', '金岸1栋');
      expect(rooms, [
        const ElectricityRoom(
          id: '81E3C6EE733048798CC518A0FAE33A03',
          name: '302',
          mertype: 'yk',
        ),
      ]);

      expect(adapter.requests.first.path, '/elepay/openElePay');
      expect(adapter.requests.first.query['openid'], 'openid_initial');
      expect(adapter.requests[1].query['connect_redirect'], '1');
    });

    test('getBalance parses resultData and persists to slot when requested',
        () async {
      final adapter = _MockHttpAdapter((options, payload) {
        if (options.uri.path == '/elepay/openElePay') {
          return ResponseBody.fromString('ok', 200);
        }
        expect(options.uri.path, '/channel/queryEleAccDetail');
        expect(payload, {
          'schoolid': '金岸公寓空调',
          'buildingid': '金岸1栋',
          'roomid': '629',
          'mertype': 'yk',
          'factorycode': 'E013',
        });
        return _encryptedJsonResponse({
          'success': true,
          'resultData': {
            'elestatus': 1,
            'eledetail': 38.52,
            'accname': 'XS-JA-1-629(学生公寓空调.金岸1栋.629)',
          },
        });
      });

      final dio = Dio()..httpClientAdapter = adapter;
      final kv = InMemoryKeyValueStore();
      final gateway = ElectricityGatewayImpl(
        dio: dio,
        sessionDelegate: _FakeSessionDelegate(),
        keyValueStore: kv,
      );

      final balance = await gateway.getBalance(
        areaName: '金岸公寓空调',
        buildingName: '金岸1栋',
        roomId: '629',
        mertype: 'yk',
        slot: 1,
      );

      expect(balance.balance, '38.52');
      expect(balance.elestatus, 1);

      final saved = await gateway.getSavedBalance(slot: 1);
      expect(saved, balance);
    });

    test(
        'recharge calls userlastbind + createPreThirdTrade, parses HTML-escaped response, and preserves friendly roomName',
        () async {
      var dirtyCallbackCount = 0;
      final adapter = _MockHttpAdapter((options, payload) {
        switch (options.uri.path) {
          case '/elepay/openElePay':
            return ResponseBody.fromString('ok', 200);
          case '/myaccount/userlastbind':
            expect(payload, {
              'payinfo': {'elepayWay': '2'},
              'eleinfo': {
                'schoolid': '金岸公寓空调',
                'buildingid': '金岸1栋',
                'roomid': '81E3C6EE733048798CC518A0FAE33A03',
                'factorycode': 'E013',
              },
              'idserial': '20230001',
            });
            return _encryptedJsonResponse({'success': true});
          case '/elepay/createPreThirdTrade':
            expect(payload, {
              'payamt': '50',
              'openid': 'openid_initial',
              'idserial': '20230001',
              'factorycode': 'E013',
              'buildingid': '金岸1栋',
              'roomid': '81E3C6EE733048798CC518A0FAE33A03',
              'schoolid': '金岸公寓空调',
              'payWay': '2',
              'mertype': 'yk',
            });
            return _htmlEscapedEncryptedResponse({
              'success': true,
              'message': '成功',
              'resultData': {'paytxamt': '50'},
            });
          default:
            fail('Unexpected path: ${options.uri.path}');
        }
      });

      final dio = Dio()..httpClientAdapter = adapter;
      final kv = InMemoryKeyValueStore();
      final gateway = ElectricityGatewayImpl(
        dio: dio,
        sessionDelegate: _FakeSessionDelegate(),
        keyValueStore: kv,
        onPersistedStateChanged: () => dirtyCallbackCount++,
      );

      await gateway.saveSavedRoom(
        const SavedElectricityRoom(
          areaName: '金岸公寓空调',
          buildingName: '金岸1栋',
          roomId: '81E3C6EE733048798CC518A0FAE33A03',
          roomName: '302',
          mertype: 'yk',
        ),
        slot: 1,
      );

      final ok = await gateway.recharge(
        areaName: '金岸公寓空调',
        buildingName: '金岸1栋',
        roomId: '81E3C6EE733048798CC518A0FAE33A03',
        mertype: 'yk',
        amount: 50,
      );

      expect(ok, isTrue);
      final slot1 = await gateway.getSavedRoom(slot: 1);
      expect(slot1?.roomName, '302');
      expect(await gateway.getSavedRoom(slot: 0), isNull);
      expect(dirtyCallbackCount, 2);
    });

    test('retries once on session expiry and throws SessionExpiredException if still expired',
        () async {
      var areaCalls = 0;
      final adapter = _MockHttpAdapter((options, payload) {
        if (options.uri.path == '/elepay/openElePay') {
          return ResponseBody.fromString('ok', 200);
        }
        areaCalls++;
        if (areaCalls == 1) {
          return _encryptedJsonResponse({
            'success': false,
            'message': 'openid无效，请重新进入',
          });
        }
        return _encryptedJsonResponse({
          'success': true,
          'resultData': {
            'schoolList': [
              {'xiaoqu': '东湖校区'},
            ],
          },
        });
      });

      final dio = Dio()..httpClientAdapter = adapter;
      final session = _FakeSessionDelegate();
      final gateway = ElectricityGatewayImpl(
        dio: dio,
        sessionDelegate: session,
        keyValueStore: InMemoryKeyValueStore(),
      );

      final areas = await gateway.getAreas();
      expect(areas.single.name, '东湖校区');
      expect(session.forcedCalls, 1);

      // Now test repeated session expiration -> throws SessionExpiredException
      final alwaysExpiredAdapter = _MockHttpAdapter((options, payload) {
        if (options.uri.path == '/elepay/openElePay') {
          return ResponseBody.fromString('ok', 200);
        }
        return _encryptedJsonResponse({
          'success': false,
          'message': '会话过期',
        });
      });
      final expiredGateway = ElectricityGatewayImpl(
        dio: Dio()..httpClientAdapter = alwaysExpiredAdapter,
        sessionDelegate: _FakeSessionDelegate(),
        keyValueStore: InMemoryKeyValueStore(),
      );

      await expectLater(
        expiredGateway.getAreas(),
        throwsA(isA<SessionExpiredException>()),
      );
    });

    test('maps auth failures, upstream changes, and Dio network errors to typed exceptions',
        () async {
      final noAuthGateway = ElectricityGatewayImpl(
        dio: Dio()..httpClientAdapter = _MockHttpAdapter((_, __) => ResponseBody.fromString('', 200)),
        sessionDelegate: _FakeSessionDelegate(initialOpenId: null),
        keyValueStore: InMemoryKeyValueStore(),
      );
      await expectLater(
        noAuthGateway.getAreas(),
        throwsA(isA<AuthorizationException>()),
      );

      final missingIdSerialGateway = ElectricityGatewayImpl(
        dio: Dio()..httpClientAdapter = _MockHttpAdapter((_, __) => ResponseBody.fromString('', 200)),
        sessionDelegate: _FakeSessionDelegate(initialIdSerial: null),
        keyValueStore: InMemoryKeyValueStore(),
      );
      await expectLater(
        missingIdSerialGateway.recharge(
          areaName: '金岸公寓空调',
          buildingName: '金岸1栋',
          roomId: '629',
          mertype: 'yk',
          amount: 10,
        ),
        throwsA(isA<AuthorizationException>()),
      );

      final upstreamChangedGateway = ElectricityGatewayImpl(
        dio: Dio()
          ..httpClientAdapter = _MockHttpAdapter((options, _) {
            if (options.uri.path == '/elepay/openElePay') {
              return ResponseBody.fromString('ok', 200);
            }
            return _encryptedJsonResponse({'unexpected_shape': 42});
          }),
        sessionDelegate: _FakeSessionDelegate(),
        keyValueStore: InMemoryKeyValueStore(),
      );
      await expectLater(
        upstreamChangedGateway.getAreas(),
        throwsA(isA<UpstreamChangedException>()),
      );

      final networkFailGateway = ElectricityGatewayImpl(
        dio: Dio()
          ..httpClientAdapter = _MockHttpAdapter((options, _) {
            if (options.uri.path == '/elepay/openElePay') {
              return ResponseBody.fromString('ok', 200);
            }
            throw DioException(
              requestOptions: options,
              type: DioExceptionType.connectionTimeout,
              message: 'timeout',
            );
          }),
        sessionDelegate: _FakeSessionDelegate(),
        keyValueStore: InMemoryKeyValueStore(),
      );
      await expectLater(
        networkFailGateway.getBuildings('金岸公寓空调'),
        throwsA(isA<NetworkFailureException>()),
      );
    });

    test('persistence handles multi-slot rooms/balances and corrupt JSON safely',
        () async {
      final logs = <String>[];
      final kv = InMemoryKeyValueStore({
        'saved_electricity_room': '{corrupt json',
      });
      final gateway = ElectricityGatewayImpl(
        dio: Dio(),
        sessionDelegate: _FakeSessionDelegate(),
        keyValueStore: kv,
        logger: (level, msg) => logs.add('${level.name}:$msg'),
      );

      expect(await gateway.getSavedRoom(slot: 0), isNull);
      expect(logs.any((l) => l.startsWith('warning:')), isTrue);

      const room0 = SavedElectricityRoom(
        areaName: '东湖校区',
        buildingName: '东湖公寓1栋',
        roomId: '302',
        roomName: '302',
        mertype: 'yk',
      );
      const room1 = SavedElectricityRoom(
        areaName: '金岸公寓空调',
        buildingName: '金岸1栋',
        roomId: '629',
        roomName: '629',
        mertype: 'yk',
      );
      await gateway.saveSavedRoom(room0, slot: 0);
      await gateway.saveSavedRoom(room1, slot: 1);
      await gateway.saveSavedBalance(
        const ElectricityBalance(balance: '12.34'),
        slot: 0,
      );
      await gateway.saveSavedBalance(
        const ElectricityBalance(balance: '56.78'),
        slot: 1,
      );

      expect(await gateway.getSavedRooms(), [room0, room1]);
      expect(
        (await gateway.getSavedBalances()).map((b) => b?.balance),
        ['12.34', '56.78'],
      );

      await gateway.clearSavedBalance(slot: 0);
      expect(await gateway.getSavedBalance(slot: 0), isNull);
      expect((await gateway.getSavedBalance(slot: 1))?.balance, '56.78');

      await gateway.clearAllSavedRooms();
      expect(await gateway.getSavedRooms(), [null, null]);
      expect(await gateway.getSavedBalances(), [null, null]);
    });
  });
}
