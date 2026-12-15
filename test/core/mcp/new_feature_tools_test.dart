import 'dart:convert';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:ChillEast/app/mcp/tools/campus_bus_tool.dart';
import 'package:ChillEast/app/mcp/tools/campus_notice_tool.dart';
import 'package:ChillEast/app/mcp/tools/classroom_tool.dart';
import 'package:ChillEast/app/mcp/tools/dormitory_tool.dart';
import 'package:ChillEast/app/mcp/tools/hot_water_tool.dart';
import 'package:ChillEast/core/mcp/models/mcp_tool.dart';
import 'package:ChillEast/features/campus_notice/models/campus_notice_models.dart';
import 'package:ChillEast/features/campus_notice/services/campus_notice_service.dart';
import 'package:ChillEast/features/dormitory/services/dormitory_service.dart';
import 'package:ChillEast/features/workspace/services/classroom_service.dart';
import 'package:ChillEast/features/workspace/services/hot_water_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeCampusNoticeService extends CampusNoticeService {
  @override
  Future<List<CampusNoticeSource>> fetchSources() async {
    return const [
      CampusNoticeSource(
        slug: 'jwc',
        name: '教务处',
        url: 'https://jwc.example.edu.cn',
        group: CampusNoticeGroup.notify,
      ),
      CampusNoticeSource(
        slug: 'xxxy',
        name: '信息学院',
        url: 'https://xxxy.example.edu.cn',
        group: CampusNoticeGroup.activity,
      ),
    ];
  }

  @override
  Future<CampusNoticeFeedPage> fetchFeed({
    required CampusNoticeGroup group,
    String? slug,
    int page = 1,
    int limit = 40,
  }) async {
    return CampusNoticeFeedPage(
      title: group.label,
      group: group,
      slug: slug,
      updatedAt: '2026-12-16T08:00:00Z',
      page: page,
      limit: limit,
      total: 2,
      totalPages: 1,
      items: const [
        CampusNoticeItem(
          id: '1',
          site: 'xxxy',
          siteName: '信息学院',
          title: '大模型技术前沿学术讲座',
          url: 'https://example.edu.cn/1',
          fullUrl: 'https://rss.example.su/full/1',
          date: '2026-12-16',
          timestamp: 1765843200,
          attachment: false,
        ),
        CampusNoticeItem(
          id: '2',
          site: 'jwc',
          siteName: '教务处',
          title: '关于期末考试安排的通知',
          url: 'https://example.edu.cn/2',
          fullUrl: 'https://rss.example.su/full/2',
          date: '2026-12-15',
          timestamp: 1765756800,
          attachment: true,
        ),
      ],
    );
  }

  @override
  Future<String> fetchFulltextBody(String fullUrl) async {
    return '<p>时间：周五 14:30</p><p>地点：十一教北 201</p>';
  }
}

class _FakeCampusBusGateway implements CampusBusGateway {
  @override
  Future<CampusBusSnapshot> fetchLiveGps() async {
    return const CampusBusSnapshot(rawPoints: [], offlineBusIds: {});
  }
}

class _FakeCampusBusTracker extends CampusBusTracker {
  @override
  List<CampusBusVehicle> process(
    CampusBusSnapshot snapshot, {
    DateTime? nowOverride,
  }) {
    return const [
      CampusBusVehicle(
        id: 1,
        point: CampusBusPoint(28.18, 113.08),
        line: 0,
        pos: 120,
        moving: true,
        offline: false,
        nearText: '图书馆附近',
      ),
    ];
  }

  @override
  List<CampusBusArrival> estimateArrivals({
    required List<CampusBusVehicle> vehicles,
    required CampusBusStop targetStop,
    required int line,
  }) {
    if (line != 0) return const [];
    return const [
      CampusBusArrival(
        busId: 1,
        line: 0,
        minutes: 2,
        stopsAway: 1,
        meters: 350,
        moving: true,
      ),
    ];
  }
}

class _FakeDormitoryService extends DormitoryService {
  int fetchCount = 0;

  @override
  Future<DormitoryInfo?> getCachedDormitoryInfo() async {
    return const DormitoryInfo(
      isAssigned: true,
      building: '丰泽6栋',
      floor: '4',
      room: '412',
      bed: '2',
    );
  }

  @override
  Future<DormitoryInfo> fetchDormitoryInfo({bool forceRefresh = false}) async {
    fetchCount++;
    return const DormitoryInfo(
      isAssigned: true,
      building: '丰泽6栋',
      floor: '4',
      room: '412',
      bed: '2',
    );
  }
}

class _FakeHotWaterService implements HotWaterService {
  String? startedPoscode;
  String? stoppedPoscode;

  @override
  Future<String?> loadSavedPoscode() async => '10086';

  @override
  Future<List<String>> loadPoscodeHistory() async => const ['10086', '10087'];

  @override
  Future<List<HotWaterRecord>> getRecords() async {
    return const [
      HotWaterRecord(
        poscode: '10086',
        beginTime: '2026-12-15 21:00',
        duration: '5分20秒',
        amount: '1.20',
      ),
    ];
  }

  @override
  Future<HotWaterValveResult> start(String poscode) async {
    startedPoscode = poscode;
    return HotWaterValveResult(poscode: poscode, posname: '丰泽6栋412');
  }

  @override
  Future<void> stop(String poscode) async {
    stoppedPoscode = poscode;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeClassroomService extends ClassroomService {
  ClassroomBorrowRequest? submittedRequest;
  String? revokedShid;
  String? revokedJyid;

  @override
  Future<ClassroomBorrowConfig> fetchBorrowConfig() async {
    return const ClassroomBorrowConfig(
      tips: '请提前两天申请',
      minReasonLength: 5,
      phoneRequired: true,
      skipReviewer: false,
    );
  }

  @override
  Future<List<ClassroomReviewer>> fetchBorrowReviewers({
    required String classroomId,
    String ywcode = '007',
  }) async {
    return const [
      ClassroomReviewer(userId: 'u1', userRealName: '张老师'),
    ];
  }

  @override
  Future<List<ClassroomBorrowRecord>> fetchBorrowRecords() async {
    return const [
      ClassroomBorrowRecord(
        classroomName: '11教-201',
        courseName: '班会',
        campus: '东湖校区',
        building: '第十一教学楼',
        weekly: '15',
        dayOfWeek: '星期三',
        node: '0102',
        classroomCapacity: '80',
        state: '待审核',
        phone: '13800000000',
        remarks: '开展主题班会活动',
        ywInstanceId: 'sh_1',
        jsjyId: 'jy_1',
      ),
    ];
  }

  @override
  Future<void> submitBorrowApplication(ClassroomBorrowRequest request) async {
    submittedRequest = request;
  }

  @override
  Future<void> revokeBorrowApplication({
    required String shid,
    required String jyid,
  }) async {
    revokedShid = shid;
    revokedJyid = jyid;
  }
}

Map<String, dynamic> _decode(McpToolResult result) {
  return jsonDecode(result.content.first.text ?? '{}') as Map<String, dynamic>;
}

void main() {
  group('CampusNoticeTool', () {
    test('lists sources, filters feed by keyword, and extracts fulltext',
        () async {
      final tool = CampusNoticeTool.create(service: _FakeCampusNoticeService());

      final sourcesRes = _decode(await tool.execute({'action': 'list_sources'}));
      expect(sourcesRes['success'], true);
      expect(sourcesRes['count'], 2);

      final feedRes = _decode(await tool.execute({
        'action': 'query',
        'group': 'activity',
        'keyword': '大模型',
      }));
      expect(feedRes['success'], true);
      expect(feedRes['count'], 1);
      expect((feedRes['items'] as List).first['title'], contains('大模型'));

      final detailRes = _decode(await tool.execute({
        'action': 'get_detail',
        'fullUrl': 'https://rss.example.su/full/1',
      }));
      expect(detailRes['success'], true);
      expect(detailRes['content'], contains('十一教北 201'));
    });
  });

  group('CampusBusTool', () {
    test('lists stops and computes arrivals for matched stop', () async {
      final tool = CampusBusTool.create(
        gateway: _FakeCampusBusGateway(),
        tracker: _FakeCampusBusTracker(),
      );

      final stopsRes = _decode(await tool.execute({'action': 'stops'}));
      expect(stopsRes['success'], true);
      expect((stopsRes['routes'] as List).length, 2);

      final liveRes = _decode(await tool.execute({
        'action': 'live',
        'stop': '图书馆',
      }));
      expect(liveRes['success'], true);
      expect(liveRes['activeVehicleCount'], 1);
      expect(liveRes['matchedStop'], isNotNull);
      final arrivalsByLine = liveRes['arrivalsByLine'] as List;
      expect(arrivalsByLine, isNotEmpty);
      expect((arrivalsByLine.first['arrivals'] as List).first['minutes'], 2);
    });
  });

  group('DormitoryTool', () {
    test('reads cached dormitory info and refreshes on demand', () async {
      final service = _FakeDormitoryService();
      final tool = DormitoryTool.create(service: service);

      final cachedRes = _decode(await tool.execute({}));
      expect(cachedRes['success'], true);
      expect(cachedRes['building'], '丰泽6栋');
      expect(service.fetchCount, 0);

      final freshRes = _decode(await tool.execute({'forceRefresh': true}));
      expect(freshRes['success'], true);
      expect(service.fetchCount, 1);
    });
  });

  group('HotWaterTool', () {
    test('queries records, previews start, and executes start/stop on confirm',
        () async {
      final service = _FakeHotWaterService();
      final tool = HotWaterTool.create(service: service);

      final devicesRes = _decode(await tool.execute({'action': 'get_devices'}));
      expect(devicesRes['lastPoscode'], '10086');

      final recordsRes =
          _decode(await tool.execute({'action': 'query_records'}));
      expect(recordsRes['count'], 1);

      final previewRes = _decode(await tool.execute({'action': 'start'}));
      expect(previewRes['requiresConfirmation'], true);
      expect(service.startedPoscode, isNull);

      final startRes = _decode(await tool.execute({
        'action': 'start',
        'confirmed': true,
      }));
      expect(startRes['success'], true);
      expect(service.startedPoscode, '10086');

      final stopRes = _decode(await tool.execute({
        'action': 'stop',
        'confirmed': true,
      }));
      expect(stopRes['success'], true);
      expect(service.stoppedPoscode, '10086');
    });
  });

  group('ClassroomBorrow tools', () {
    test('queries info, validates, previews, submits, and revokes', () async {
      final service = _FakeClassroomService();
      final infoTool = ClassroomBorrowInfoTool.create(service: service);
      final submitTool = ClassroomBorrowSubmitTool.create(service: service);
      final revokeTool = ClassroomBorrowRevokeTool.create(service: service);

      final configRes = _decode(await infoTool.execute({'action': 'config'}));
      expect(configRes['minReasonLength'], 5);

      final reviewersRes = _decode(await infoTool.execute({
        'action': 'reviewers',
        'classroomId': 'r1',
      }));
      expect((reviewersRes['reviewers'] as List).first['name'], '张老师');

      final recordsRes = _decode(await infoTool.execute({'action': 'records'}));
      expect((recordsRes['records'] as List).first['shid'], 'sh_1');

      // Validation error when reason too short
      final invalidRes = await submitTool.execute({
        'classroomId': 'r1',
        'borrowDate': '2026-12-20',
        'section': '0102',
        'applyReason': '太短',
        'phone': '13800000000',
      });
      expect(invalidRes.isError, true);

      // Preview when confirmed=false
      final previewRes = _decode(await submitTool.execute({
        'classroomId': 'r1',
        'classroomName': '11教-201',
        'borrowDate': '2026-12-20',
        'section': '0102',
        'applyReason': '开展学院主题班会活动',
        'phone': '13800000000',
      }));
      expect(previewRes['requiresConfirmation'], true);
      expect(service.submittedRequest, isNull);

      // Submit when confirmed=true
      final submitRes = _decode(await submitTool.execute({
        'classroomId': 'r1',
        'borrowDate': '2026-12-20',
        'section': '0102',
        'applyReason': '开展学院主题班会活动',
        'phone': '13800000000',
        'confirmed': true,
      }));
      expect(submitRes['success'], true);
      expect(service.submittedRequest?.userIds, 'u1');

      // Revoke
      final revokePreview = _decode(await revokeTool.execute({
        'shid': 'sh_1',
        'jyid': 'jy_1',
      }));
      expect(revokePreview['requiresConfirmation'], true);
      expect(service.revokedShid, isNull);

      final revokeDone = _decode(await revokeTool.execute({
        'shid': 'sh_1',
        'jyid': 'jy_1',
        'confirmed': true,
      }));
      expect(revokeDone['success'], true);
      expect(service.revokedShid, 'sh_1');
      expect(service.revokedJyid, 'jy_1');
    });
  });
}
