import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:chilleast_server/chilleast_server.dart';
import 'package:http/http.dart' as http;
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:test/test.dart';

class _FakeCampusCardGateway implements CampusCardGateway {
  @override
  String? get openid => 'openid-1';

  @override
  CampusCardInfo? get cachedInfo => null;

  @override
  Future<CampusCardInfo?> getStoredCardInfo() async => null;

  @override
  Future<void> clearSession() async {}

  @override
  Future<CampusCardPaymentCode> fetchPaymentCode({
    bool forceRefresh = false,
  }) async =>
      const CampusCardPaymentCode(
        qrBase64: 'ZmFrZS1xcg==',
        paycode: '998877',
        info: '55.50',
      );

  @override
  Future<CampusCardInfo> fetchRechargeInfo({
    bool forceRefresh = false,
  }) async =>
      CampusCardInfo(
        name: '测试同学',
        idserial: '20230001',
        balance: '55.50',
      );

  @override
  Future<String> getAlipayForm(double amount) async => '<form></form>';

  @override
  Future<WeChatRechargeOrder> createWeChatOrder(double amount) async =>
      throw UnimplementedError();

  @override
  Future<String?> getWeChatDeepLink(String mwebUrl) async => null;

  @override
  Future<WeChatPayStatusResult> queryWeChatPayStatus({
    required String partnerjourno,
    required String returnurl,
  }) async =>
      throw UnimplementedError();

  @override
  Future<Map<String, dynamic>> queryOrderStatus(String paycode) async =>
      const {'status': 'ok'};

  @override
  String getCampusCardHomeUrl() => 'https://fin-serv.hunau.edu.cn';
}

class _FakeTransactionGateway implements TransactionGateway {
  @override
  Future<List<TransactionRecord>> queryTransactions({
    required String beginDate,
    required String endDate,
    required String tradeType,
  }) async =>
      [
        const TransactionRecord(
          merchantName: '第一食堂',
          amount: '-12.50',
          time: '2026-01-01 12:00',
          tradeType: '1',
        ),
      ];
}

class _FakeDormitoryGateway implements DormitoryGateway {
  @override
  Future<DormitoryInfo?> getCachedDormitoryInfo() async => null;

  @override
  Future<void> saveCachedDormitoryInfo(DormitoryInfo info) async {}

  @override
  Future<void> clearCache() async {}

  @override
  Future<DormitoryInfo> fetchDormitoryInfo({
    bool forceRefresh = false,
  }) async =>
      const DormitoryInfo(
        isAssigned: true,
        building: '金岸1栋',
        room: '302',
        fields: [
          DormitoryField(code: 'building', label: '楼栋', value: '金岸1栋'),
          DormitoryField(code: 'room', label: '房间', value: '302'),
        ],
      );
}

class _FakeSunshineGateway implements SunshineGateway {
  @override
  Future<SunshineStatistics> fetchStatistics() async =>
      const SunshineStatistics('10', '2', '8');

  @override
  Future<List<SunshineLetter>> fetchLetters() async => const [
        SunshineLetter(
          id: 'let-1',
          title: '图书馆空调建议',
          department: '后勤保障中心',
          type: '建议',
          date: '2026-01-01',
          status: '2',
        ),
      ];

  @override
  Future<SunshineTicketDetail> fetchTicketDetail(String id) async =>
      SunshineTicketDetail(
        id: id,
        title: '图书馆空调建议',
        submitter: '张*',
        content: '建议调高温度',
        status: '2',
      );

  @override
  Future<SunshineFormData> fetchForm() async => const SunshineFormData(
        SunshineIdentity(
          '测试同学',
          '男',
          '13800000000',
          'test@hunau.edu.cn',
        ),
        [
          SunshineDepartment('DEP01', '后勤保障中心'),
        ],
      );

  @override
  Future<String> submit({
    required SunshineIdentity identity,
    required SunshineDepartment department,
    required String type,
    required String title,
    required String content,
    required String phone,
    required String email,
    required String finishTime,
  }) async =>
      '1';
}

class _FakeRepairGateway implements RepairGateway {
  @override
  String? get bxptUserId => 'bx-1';

  @override
  void invalidateSession() {}

  @override
  Future<List<RepairOrder>> fetchOrders({
    required bool ongoing,
    bool isDraft = false,
    int pageIndex = 1,
    int pageSize = 10,
  }) async =>
      [
        RepairOrder(
          id: 'rep-1',
          code: 'BX2026001',
          title: '水龙头漏水',
          description: '302卫生间水龙头漏水',
          catalog: '后勤报修',
          status: '处理中',
          statusId: '1',
          createdAt: DateTime(2026, 1, 1),
          closedAt: null,
          department: '后勤保障中心',
          applicant: '测试同学',
          applicantDepartment: '信息学院',
          phone: '13800000000',
          handler: '张师傅',
          handlerDepartment: '维修班',
          handleResult: '',
          userResponse: '',
          supplement: '',
          priority: '普通',
          currentNode: '维修中',
        ),
      ];

  @override
  Future<RepairFormSession> loadForm(RepairCatalog catalog) async =>
      RepairFormSession(
        catalog: catalog,
        instanceId: 'inst-1',
        ciType: 'ci-1',
        nodeId: 'node-1',
        submitActionId: 'act-submit',
        formRuleId: 'rule-1',
        fields: const [
          RepairField(
            name: 'wtmsh',
            label: '问题描述',
            editor: 'textarea',
            required: true,
            hidden: false,
            readonly: false,
          ),
        ],
        initialValues: const {},
      );

  @override
  Future<RepairFormSession> loadDraftForm(RepairOrder order) =>
      loadForm(RepairCatalogs.catalogs.first);

  @override
  Future<List<RepairChoice>> references(String type, {String query = ''}) async =>
      const [];

  @override
  Future<List<RepairChoice>> lookup(
    String lookupType, {
    List<String>? notInNames,
  }) async =>
      const [];

  @override
  Future<String> submit(
    RepairFormSession session,
    Map<String, dynamic> values, {
    bool isDraft = false,
  }) async =>
      session.instanceId;

  @override
  Future<RepairAttachment> uploadAttachment(
    RepairFormSession session,
    RepairField field, {
    required List<int> bytes,
    required String fileName,
  }) async =>
      RepairAttachment(
        id: 'att-1',
        fileName: fileName,
        downloadUrl: 'https://example.com/$fileName',
      );

  @override
  Future<void> deleteAttachment(String fileId) async {}

  @override
  Future<List<RepairAttachment>> fetchDraftAttachments(
    String instanceId,
    String fieldName,
  ) async =>
      const [];

  @override
  Future<RepairOrder> fetchOrderDetail(RepairOrder order) async => order;

  @override
  Future<RepairOrder> fetchOrderDetailById(String orderId) async =>
      (await fetchOrders(ongoing: true)).first;

  @override
  Future<bool> executeAction(
    RepairOrder order,
    RepairAction action, {
    Map<String, dynamic>? extraValues,
  }) async =>
      true;

  @override
  Future<bool> cancelOrder(RepairOrder order, {RepairAction? action}) async =>
      true;

  @override
  Future<Uint8List?> fetchAuthenticatedImageBytes(String url) async => null;
}

class _FakeLeaveGateway implements LeaveGateway {
  @override
  Future<List<LeaveDictItem>> fetchTypes() async => const [
        LeaveDictItem(id: '01', name: '事假'),
      ];

  @override
  Future<List<RegionNode>> fetchRegions() async => const [];

  @override
  Future<LeaveDuration> calculate(String start, String end) async =>
      const LeaveDuration(days: 1, hours: 0);

  @override
  Future<List<LeaveRecord>> fetchList() async => const [
        LeaveRecord(
          id: 'lv-1',
          typeName: '事假',
          reason: '回家',
          startTime: '2026-01-02 08:00',
          endTime: '2026-01-03 08:00',
          auditStatus: '9',
        ),
      ];

  @override
  Future<LeaveDetail> fetchRecord(String id) async =>
      const LeaveDetail({'id': 'lv-1'});

  @override
  Future<void> submit({
    required Map<String, String> fields,
    List<int>? attachmentBytes,
    String? attachmentFilename,
  }) async {}

  @override
  Future<void> delete(String id) async {}
}

class _FakeQuestionnaireGateway implements QuestionnaireGateway {
  @override
  Future<List<QuestionnaireItem>> fetchList() async => const [
        QuestionnaireItem(
          dm: 'q-1',
          title: '教学满意度调查',
          startTime: '2026-01-01',
          endTime: '2026-01-31',
          taskTimeM: 'tm-1',
          zt: '0',
        ),
      ];

  @override
  Future<QuestionnaireDetail> fetchDetail(QuestionnaireItem item) async =>
      QuestionnaireDetail(
        dm: item.dm,
        title: item.title,
        jgM: 'jgm-1',
        questions: const [],
      );

  @override
  Future<void> submit({
    required QuestionnaireDetail detail,
    required Map<String, dynamic> answers,
  }) async {}
}

class _FakeCloudiskGateway implements CloudiskGateway {
  @override
  void invalidateSession() {}

  @override
  Future<CloudiskSession> ensureSession({bool forceRefresh = false}) async =>
      const CloudiskSession(
        puid: 'puid-1',
        rootDirId: 'root-1',
        enc: 'enc-0',
        token: 'tok-1',
      );

  @override
  Future<CloudiskListResult> listRes({
    required String parentId,
    int page = 1,
    int size = 60,
  }) async =>
      const CloudiskListResult(
        totalCount: 1,
        entries: [
          {
            'resid': 'res-1',
            'encryptedId': 'enc-1',
            'name': 'notes.txt',
            'isFolder': false,
            'size': 12,
          },
        ],
      );

  @override
  Future<Map<String, dynamic>> uploadJson({
    required String folderId,
    required String filename,
    required List<int> bytes,
  }) async =>
      {'uploaded': true, 'filename': filename, 'size': bytes.length};

  @override
  Future<void> deleteRes({
    required String resid,
    required String encryptedId,
    required String puid,
  }) async {}

  @override
  Future<List<int>> downloadBytes({
    required String resid,
    required String encryptedId,
    required String puid,
    required String folderId,
  }) async =>
      utf8.encode('hello cloudisk');
}

void main() {
  group('Campus life, sunshine, repair, xgxt, cloudisk routes', () {
    late HttpServer server;
    late Uri baseUri;

    setUp(() async {
      final handler = createCampusServerHandler(
        electricityGateway: MockElectricityGateway(),
        campusCardGateway: _FakeCampusCardGateway(),
        transactionGateway: _FakeTransactionGateway(),
        dormitoryGateway: _FakeDormitoryGateway(),
        sunshineGateway: _FakeSunshineGateway(),
        repairGateway: _FakeRepairGateway(),
        leaveGateway: _FakeLeaveGateway(),
        questionnaireGateway: _FakeQuestionnaireGateway(),
        cloudiskGateway: _FakeCloudiskGateway(),
      );
      server = await shelf_io.serve(handler, '127.0.0.1', 0);
      baseUri = Uri.parse('http://127.0.0.1:${server.port}');
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('/api/campus/card*, /api/campus/dormitory work', () async {
      final cardRes = await http.get(baseUri.resolve('/api/campus/card'));
      expect(cardRes.statusCode, 200);
      expect(
        ((jsonDecode(cardRes.body) as Map)['data'] as Map)['balance'],
        '55.50',
      );

      final codeRes =
          await http.get(baseUri.resolve('/api/campus/card/payment-code'));
      expect(codeRes.statusCode, 200);
      expect(
        ((jsonDecode(codeRes.body) as Map)['data'] as Map)['paycode'],
        '998877',
      );

      final txRes =
          await http.get(baseUri.resolve('/api/campus/card/records?days=7'));
      expect(txRes.statusCode, 200);
      expect(((jsonDecode(txRes.body) as Map)['data'] as List).length, 1);

      final dormRes =
          await http.get(baseUri.resolve('/api/campus/dormitory'));
      expect(dormRes.statusCode, 200);
      expect(
        (((jsonDecode(dormRes.body) as Map)['data'] as Map)['fields'] as List)
            .length,
        2,
      );
    });

    test('/api/sunshine/* and /api/campus/sunshine/* work', () async {
      final depRes =
          await http.get(baseUri.resolve('/api/sunshine/departments'));
      expect(depRes.statusCode, 200);
      expect(
        (((jsonDecode(depRes.body) as Map)['data'] as Map)['departments']
                as List)
            .length,
        1,
      );

      final lettersRes =
          await http.get(baseUri.resolve('/api/campus/sunshine/letters'));
      expect(lettersRes.statusCode, 200);
      expect(
        (((jsonDecode(lettersRes.body) as Map)['data'] as Map)['letters']
                as List)
            .length,
        1,
      );

      final submitRes = await http.post(
        baseUri.resolve('/api/sunshine/submit'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'title': '建议',
          'content': '内容',
          'departmentCode': 'DEP01',
        }),
      );
      expect(submitRes.statusCode, 200);
      expect(
        ((jsonDecode(submitRes.body) as Map)['data'] as Map)['success'],
        isTrue,
      );
    });

    test('/api/repair/* and /api/campus/repair/* work', () async {
      final catRes = await http.get(baseUri.resolve('/api/repair/catalogs'));
      expect(catRes.statusCode, 200);
      expect(((jsonDecode(catRes.body) as Map)['data'] as List).length, 4);

      final ordersRes =
          await http.get(baseUri.resolve('/api/campus/repair/orders'));
      expect(ordersRes.statusCode, 200);
      expect(((jsonDecode(ordersRes.body) as Map)['data'] as List).length, 1);

      final submitRes = await http.post(
        baseUri.resolve('/api/repair/submit'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'description': '水龙头漏水'}),
      );
      expect(submitRes.statusCode, 200);
      expect(
        ((jsonDecode(submitRes.body) as Map)['data'] as Map)['success'],
        isTrue,
      );

      final cancelRes = await http.post(
        baseUri.resolve('/api/repair/cancel'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'orderId': 'rep-1'}),
      );
      expect(cancelRes.statusCode, 200);
    });

    test('/api/xgxt/* leave and questionnaires work', () async {
      final listRes = await http.get(baseUri.resolve('/api/xgxt/leave'));
      expect(listRes.statusCode, 200);
      expect(((jsonDecode(listRes.body) as Map)['data'] as List).length, 1);

      final durRes = await http.get(
        baseUri.resolve(
          '/api/xgxt/leave/duration?start=2026-01-01 08:00&end=2026-01-02 08:00',
        ),
      );
      expect(durRes.statusCode, 200);

      final submitLeaveRes = await http.post(
        baseUri.resolve('/api/xgxt/leave'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'fields': {'reason': '回家'},
        }),
      );
      expect(submitLeaveRes.statusCode, 200);

      final qListRes =
          await http.get(baseUri.resolve('/api/xgxt/questionnaires'));
      expect(qListRes.statusCode, 200);
      expect(((jsonDecode(qListRes.body) as Map)['data'] as List).length, 1);

      final qDetailRes = await http.get(
        baseUri.resolve('/api/xgxt/questionnaires/detail?taskTime=tm-1'),
      );
      expect(qDetailRes.statusCode, 200);
    });

    test('/api/cloudisk/* and /api/study/cloudisk/* work including download',
        () async {
      final filesRes = await http.get(baseUri.resolve('/api/cloudisk/files'));
      expect(filesRes.statusCode, 200);
      expect(
        (((jsonDecode(filesRes.body) as Map)['data'] as Map)['files'] as List)
            .length,
        1,
      );

      final uploadRes = await http.post(
        baseUri.resolve('/api/study/cloudisk/upload'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'filename': 'test.txt',
          'contentBase64': base64Encode(utf8.encode('abc')),
        }),
      );
      expect(uploadRes.statusCode, 200);

      final downloadRes = await http.get(
        baseUri.resolve(
          '/api/cloudisk/download?resid=res-1&encryptedId=enc-1&filename=notes.txt',
        ),
      );
      expect(downloadRes.statusCode, 200);
      expect(downloadRes.headers['content-type'], 'application/octet-stream');
      expect(downloadRes.body, 'hello cloudisk');
    });
  });
}
