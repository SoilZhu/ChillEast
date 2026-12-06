import 'dart:convert';
import 'dart:io' as io;
import 'dart:typed_data';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart' as webview;
import 'package:flutter_test/flutter_test.dart';
import 'package:ChillEast/core/network/cookie_manager.dart';
import 'package:ChillEast/core/network/dio_client.dart';
import 'package:ChillEast/features/workspace/models/classroom_model.dart';
import 'package:ChillEast/features/workspace/models/electricity_model.dart';
import 'package:ChillEast/features/workspace/models/transaction_model.dart';
import 'package:ChillEast/features/workspace/services/classroom_service.dart';

class _FakeBrowserPlatform extends webview.InAppWebViewPlatform {
  @override
  webview.PlatformCookieManager createPlatformCookieManager(
          webview.PlatformCookieManagerCreationParams params) =>
      _FakeCookieManager();
}

class _FakeCookieManager extends webview.PlatformCookieManager {
  _FakeCookieManager()
      : super.implementation(const webview.PlatformCookieManagerCreationParams());

  @override
  Future<bool> deleteAllCookies() async => true;
}

class _MockDioAdapter implements HttpClientAdapter {
  int statusCode = 200;
  dynamic responseData = '';
  RequestOptions? lastOptions;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    lastOptions = options;
    final String bodyStr = responseData is String ? responseData : jsonEncode(responseData);
    final isHtml = responseData is String && responseData.trimLeft().startsWith('<');
    final contentType = isHtml ? 'text/html; charset=utf-8' : 'application/json; charset=utf-8';
    return ResponseBody.fromString(
      bodyStr,
      statusCode,
      headers: {
        Headers.contentTypeHeader: [contentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late io.Directory tempDir;
  late _MockDioAdapter adapter;
  late DioClient dioClient;

  setUpAll(() async {
    tempDir = await io.Directory.systemTemp.createTemp('workspace-test-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'),
            (call) async => tempDir.path);
    webview.InAppWebViewPlatform.instance = _FakeBrowserPlatform();
    final cookieManager = AppCookieManager();
    await cookieManager.initialize();
    dioClient = DioClient(cookieManager: cookieManager);
    await dioClient.initialize();
  });

  setUp(() {
    adapter = _MockDioAdapter();
    dioClient.dio.httpClientAdapter = adapter;
  });

  tearDownAll(() async {
    await tempDir.delete(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('plugins.flutter.io/path_provider'), null);
  });

  group('TransactionRecord and TransactionType Tests', () {
    test('TransactionRecord fromJson handles key fallbacks', () {
      final json1 = {
        'mername': '教工食堂',
        'txamt': '15.50',
        'txdate': '2026-10-18 12:30:00',
        'tradeType': '1',
      };
      final t1 = TransactionRecord.fromJson(json1);
      expect(t1.merchantName, '教工食堂');
      expect(t1.amount, '15.50');
      expect(t1.time, '2026-10-18 12:30:00');
      expect(t1.tradeType, '1');

      // Alternative keys (mercname, paytime, tradetype, etc.)
      final json2 = {
        'mercname': '红旗超市',
        'txamt': '20.00',
        'paytime': '2026-10-18 13:00:00',
        'type': '2',
      };
      final t2 = TransactionRecord.fromJson(json2);
      expect(t2.merchantName, '红旗超市');
      expect(t2.time, '2026-10-18 13:00:00');
      expect(t2.tradeType, '2');

      final json3 = {'txtype': '3'};
      expect(TransactionRecord.fromJson(json3).tradeType, '3');
    });

    test('TransactionType enum values and labels', () {
      expect(TransactionType.all.value, '-1');
      expect(TransactionType.all.label, '全部');

      expect(TransactionType.consume.value, '1');
      expect(TransactionType.consume.label, '消费');

      expect(TransactionType.recharge.value, '2');
      expect(TransactionType.recharge.label, '充值');

      expect(TransactionType.subsidy.value, '3');
      expect(TransactionType.subsidy.label, '补助');

      expect(TransactionType.transfer.value, '4');
      expect(TransactionType.transfer.label, '转账');
    });
  });

  group('ClassroomModel and Options Tests', () {
    test('ClassroomModel fromJson supports YDJWXT and legacy keys', () {
      final model = ClassroomModel.fromJson({
        'classroomId': '1001',
        'classroomname': '十教南201',
        'seatnumber': '120',
        'xqmc': '主校区',
      }, buildingName: '主校区-十教');
      expect(model.jsmc, '十教南201');
      expect(model.zws, '120');
      expect(model.buildingName, '主校区-十教');

      final empty = ClassroomModel.fromJson({});
      expect(empty.jsmc, '');
      expect(empty.zws, '0');
    });

    test('ClassroomInquiryOptions instantiates properly', () {
      final options = ClassroomInquiryOptions(
        campuses: const [ClassroomCampus(campusId: '1', campusName: '主校区')],
        buildings: const [
          ClassroomBuilding(buildingId: '10', buildingName: '十教'),
        ],
        nodes: const [ClassroomNode(nodeId: '01', nodeName: '01')],
        roomTypes: const [ClassroomTypeOption(code: '01', name: '一般教室')],
        dateRange: ClassroomDateRange(
          startDate: DateTime(2026, 9, 1),
          endDate: DateTime(2027, 1, 15),
        ),
      );
      expect(options.campuses.single.campusName, '主校区');
      expect(options.buildings.single.buildingId, '10');
      expect(options.nodes.single.nodeId, '01');
      expect(options.roomTypes.single.code, '01');
      expect(options.dateRange?.startDate, DateTime(2026, 9, 1));
    });
  });

  group('ClassroomService Tests', () {
    test('fetchOptions parses YDJWXT JSON payloads properly', () async {
      final service = ClassroomService(
        dioClient: dioClient,
        tokenDelegate: _MockYdjwxtTokenDelegate(),
      );
      dioClient.dio.interceptors.clear();
      adapter.statusCode = 200;

      final fakeGateway = _FakeClassroomGateway();
      final wrappedService = ClassroomService(gateway: fakeGateway);
      final options = await wrappedService.fetchOptions();

      expect(options.buildings.single.buildingName, '第十教学楼');
      expect(options.nodes.length, 2);
      expect(options.campuses.single.campusName, '主校区');
      expect(service, isNotNull);
    });

    test('fetchOptions rethrows on failure', () async {
      adapter.statusCode = 500;
      adapter.responseData = 'Error';

      final service = ClassroomService(
        dioClient: dioClient,
        tokenDelegate: _MockYdjwxtTokenDelegate(),
      );
      expect(() => service.fetchOptions(), throwsA(isA<Exception>()));
    });

    test('queryClassrooms passes correct query parameters and parses results', () async {
      adapter.statusCode = 200;
      adapter.responseData = {
        'code': '1',
        'Msg': 'success',
        'data': [
          {
            'teachingBuildingName': '主校区-第十教学楼',
            'classroomList': [
              {'classroomname': '十教南101', 'seatnumber': '80'},
              {'classroomname': '十教南102', 'seatnumber': '100'},
            ],
          }
        ],
      };

      final service = ClassroomService(
        dioClient: dioClient,
        tokenDelegate: _MockYdjwxtTokenDelegate(),
      );
      final list = await service.queryClassrooms(
        date: '2026-12-07',
        nodeId: '0102',
        buildingId: '10',
        roomTypeCode: '01',
      );

      expect(list.length, 2);
      expect(list[0].jsmc, '十教南101');
      expect(list[0].zws, '80');
      expect(list[0].buildingName, '主校区-第十教学楼');
      expect(list[1].jsmc, '十教南102');

      expect(adapter.lastOptions?.queryParameters['date'], '2026-12-07');
      expect(adapter.lastOptions?.queryParameters['nodeId'], '0102');
      expect(adapter.lastOptions?.queryParameters['buildingId'], '10');
      expect(adapter.lastOptions?.queryParameters['fjxsjdm'], '01');
    });

    test('queryClassrooms rethrows on failure', () async {
      adapter.statusCode = 500;
      adapter.responseData = 'Server error';

      final service = ClassroomService(
        dioClient: dioClient,
        tokenDelegate: _MockYdjwxtTokenDelegate(),
      );
      expect(
        () => service.queryClassrooms(
          date: '2026-12-07',
          nodeId: '0102',
          buildingId: '10',
        ),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('ElectricityModel Tests', () {
    test('ElectricityArea fromJson handles xiaoqu / schoolname fallback', () {
      final a1 = ElectricityArea.fromJson({'xiaoqu': '东湖校区'});
      expect(a1.id, '东湖校区');
      expect(a1.name, '东湖校区');

      final a2 = ElectricityArea.fromJson({'schoolname': '修业校区'});
      expect(a2.id, '修业校区');

      final a3 = ElectricityArea.fromJson({'schoolid': '10542'});
      expect(a3.id, '10542');
    });

    test('ElectricityBuilding fromJson handles buildingname and buildingid', () {
      final b1 = ElectricityBuilding.fromJson({'buildingname': '丰泽1栋', 'buildingid': 'F1'});
      expect(b1.id, 'F1');
      expect(b1.name, '丰泽1栋');

      final b2 = ElectricityBuilding.fromJson({'buildname': '芷兰2栋', 'buildid': 'Z2'});
      expect(b2.id, 'Z2');
      expect(b2.name, '芷兰2栋');

      final b3 = ElectricityBuilding.fromJson({'buildingname': '金岸3栋'});
      expect(b3.id, '金岸3栋');
      expect(b3.name, '金岸3栋');
    });

    test('ElectricityRoom fromJson handles roomname, roomid, and mertype', () {
      final r1 = ElectricityRoom.fromJson({'roomname': '629', 'roomid': 'R629', 'mertype': 'rt'});
      expect(r1.id, 'R629');
      expect(r1.name, '629');
      expect(r1.mertype, 'rt');

      final r2 = ElectricityRoom.fromJson({});
      expect(r2.id, '');
      expect(r2.name, '');
      expect(r2.mertype, 'yk');
    });

    test('ElectricityBalanceInfo fromJson and toJson handle balance keys and status', () {
      final json1 = {
        'eledetail': '45.60',
        'eleaccdetail': '金岸公寓空调-金岸1栋-629',
        'accname': '629室',
        'elestatus': 1,
      };
      final info1 = ElectricityBalanceInfo.fromJson(json1);
      expect(info1.balance, '45.60');
      expect(info1.detail, '金岸公寓空调-金岸1栋-629');
      expect(info1.accname, '629室');
      expect(info1.elestatus, 1);

      final out = info1.toJson();
      expect(out['balance'], '45.60');
      expect(out['elestatus'], 1);

      // String status and alternative balance keys
      final json2 = {
        'balance': '12.34',
        'elestatus': '0',
      };
      final info2 = ElectricityBalanceInfo.fromJson(json2);
      expect(info2.balance, '12.34');
      expect(info2.elestatus, 0);

      final json3 = {'syje': '88.88'};
      expect(ElectricityBalanceInfo.fromJson(json3).balance, '88.88');
    });

    test('SavedElectricityRoom equality, hashCode, fromJson and toJson', () {
      const roomA = SavedElectricityRoom(
        areaName: '东湖校区',
        buildingName: '金岸1栋',
        roomId: '101',
        roomName: '101室',
        mertype: 'yk',
      );
      const roomB = SavedElectricityRoom(
        areaName: '东湖校区',
        buildingName: '金岸1栋',
        roomId: '101',
        roomName: '101室',
        mertype: 'yk',
      );
      const roomC = SavedElectricityRoom(
        areaName: '东湖校区',
        buildingName: '金岸2栋',
        roomId: '102',
        roomName: '102室',
        mertype: 'rt',
      );

      expect(roomA, equals(roomB));
      expect(roomA.hashCode, equals(roomB.hashCode));
      expect(roomA == roomC, isFalse);

      final json = roomA.toJson();
      final revived = SavedElectricityRoom.fromJson(json);
      expect(revived, equals(roomA));
    });
  });
}

class _MockYdjwxtTokenDelegate implements YdjwxtTokenDelegate {
  @override
  Future<String> getToken({bool forceRefresh = false}) async => 'mock-token';
}

class _FakeClassroomGateway implements ClassroomGateway {
  @override
  Future<List<ClassroomBuilding>> fetchBuildings({String campusId = ''}) async =>
      const [ClassroomBuilding(buildingId: '10', buildingName: '第十教学楼')];

  @override
  Future<ClassroomInquiryOptions> fetchOptions({String campusId = ''}) async =>
      const ClassroomInquiryOptions(
        campuses: [ClassroomCampus(campusId: '1', campusName: '主校区')],
        buildings: [ClassroomBuilding(buildingId: '10', buildingName: '第十教学楼')],
        nodes: [
          ClassroomNode(nodeId: '01', nodeName: '01'),
          ClassroomNode(nodeId: '02', nodeName: '02'),
        ],
        roomTypes: [ClassroomTypeOption(code: '01', name: '一般教室')],
      );

  @override
  Future<List<ClassroomModel>> queryClassrooms({
    required String date,
    required String nodeId,
    String buildingId = '',
    String roomTypeCode = '',
  }) async =>
      const [];

  @override
  Future<ClassroomBorrowConfig> fetchBorrowConfig() async =>
      const ClassroomBorrowConfig();

  @override
  Future<List<ClassroomReviewer>> fetchBorrowReviewers({
    required String classroomId,
    String ywcode = '007',
  }) async =>
      const [];

  @override
  Future<void> uploadBorrowAttachment({
    required List<int> bytes,
    required String filename,
  }) async {}

  @override
  Future<void> submitBorrowApplication(ClassroomBorrowRequest request) async {}

  @override
  Future<List<ClassroomBorrowRecord>> fetchBorrowRecords() async => const [];

  @override
  Future<void> revokeBorrowApplication({
    required String shid,
    required String jyid,
  }) async {}
}
