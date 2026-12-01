import 'dart:convert';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:test/test.dart';

void main() {
  group('RepairCatalogs', () {
    test('resolves catalog by id, processId, title, and keyword fallback', () {
      final byId = RepairOrder.fromJson({
        'id': 'o1',
        'service_catalog': {'id': RepairCatalogs.catalogs[1].id},
      });
      expect(RepairCatalogs.resolveCatalog(byId).title, '校园网络报修');

      final byProcess = RepairOrder.fromJson({
        'id': 'o2',
        'process': {'id': RepairCatalogs.catalogs[2].processId},
      });
      expect(RepairCatalogs.resolveCatalog(byProcess).title, '一校通报修');

      final byKeyword = RepairOrder.fromJson({
        'id': 'o3',
        'dynamic_title': '业务系统无法登录',
      });
      expect(RepairCatalogs.resolveCatalog(byKeyword).title, '业务系统报修');

      final fallback = RepairOrder.fromJson({'id': 'o4'});
      expect(RepairCatalogs.resolveCatalog(fallback).title, '后勤报修');
    });
  });

  group('RepairParser', () {
    test('buildOrdersQuery builds draft, ongoing, and finished queries', () {
      final draft = RepairParser.buildOrdersQuery(
        ongoing: false,
        isDraft: true,
        userId: 'u1',
        pageIndex: 1,
        pageSize: 20,
      );
      expect(draft.method, '/v2/workorder/data/officePage');
      expect((draft.params[1] as Map)['pageIndex'], '1');

      final ongoing = RepairParser.buildOrdersQuery(
        ongoing: true,
        isDraft: false,
        userId: 'u1',
        pageIndex: 2,
        pageSize: 10,
      );
      expect(ongoing.method, '/v2/service/portal/workorderData/ongoingPage');

      final finished = RepairParser.buildOrdersQuery(
        ongoing: false,
        isDraft: false,
        userId: 'u1',
        pageIndex: 1,
        pageSize: 10,
      );
      expect(finished.method, '/v2/service/portal/workorderData/finishPage');
    });

    test('parseOrderList parses valid rows and ignores non-list payloads', () {
      expect(RepairParser.parseOrderList(null), isEmpty);
      expect(RepairParser.parseOrderList({'data': 'bad'}), isEmpty);

      final orders = RepairParser.parseOrderList({
        'data': [
          {
            'id': '100',
            'code': 'WO-100',
            'dynamic_title': '后勤宿舍灯管坏了',
            'wtmsh': '灯管闪烁',
            'flow_status': {'id': 'CLOSED', 'display_name': '已完成'},
            'create_time': 1700000000000,
          },
        ],
      });
      expect(orders, hasLength(1));
      expect(orders.first.id, '100');
      expect(orders.first.catalog, '后勤报修');
      expect(orders.first.isDone, isTrue);
      expect(orders.first.isDraft, isFalse);
    });

    test('parseFormSession and buildSubmitParams handle fields and dates', () {
      final constructJson = jsonEncode({
        'ciType': 'ci-type-1',
        'components': [
          {'name': 'grp', 'editor': 'group', 'label': 'Group'},
          {'name': 'wtmsh', 'editor': 'textarea', 'label': '问题描述', 'required': true},
          {'name': 'yyrq', 'editor': 'datepicker', 'label': '预约日期'},
          {'name': 'scwttp', 'editor': 'upload', 'label': '上传图片'},
        ],
        'rules': [
          {'rule_id': 'rule-1'},
        ],
      });

      final session = RepairParser.parseFormSession(
        catalog: RepairCatalogs.catalogs.first,
        instanceId: 'inst-1',
        detail: const {},
        formResult: [
          {'constructData': constructJson},
        ],
        actions: [
          {'id': 'act-submit', 'name': '提交', 'display_name': '提交'},
          {'id': 'act-draft', 'name': '存草稿', 'display_name': '保存草稿'},
        ],
        nodeId: 'node-1',
        uid: 'uid-1',
        realName: '张三',
        username: '20240001',
      );

      expect(session.ciType, 'ci-type-1');
      expect(session.submitActionId, 'act-submit');
      expect(session.saveDraftActionId, 'act-draft');
      expect(session.formRuleId, 'rule-1');
      expect(session.fields.map((f) => f.name), ['wtmsh', 'yyrq', 'scwttp']);
      expect(session.fields[0].isMultiline, isTrue);
      expect(session.fields[1].isDate, isTrue);
      expect(session.fields[2].isUpload, isTrue);

      final params = RepairParser.buildSubmitParams(
        session,
        {
          'wtmsh': '水龙头漏水',
          'yyrq': '2026-12-01 10:30:00',
          'area': {'id': 'area-1', 'name': '东苑'},
        },
        isDraft: false,
      );
      expect(params[0], 'act-submit');
      final payloadList = params[1] as List;
      final sanitized = payloadList[1] as Map<String, dynamic>;
      expect(sanitized['wtmsh'], '水龙头漏水');
      expect(sanitized['yyrq'], isA<int>());
      expect(sanitized['area'], 'area-1');
      expect(sanitized['scwttp'], 0);
      expect(params[2], ['rule-1']);
    });

    test('parseReferenceChoices, parseLookupChoices, and parseDateToTimestamp', () {
      final refs = RepairParser.parseReferenceChoices({
        'data': [
          {'id': 'r1', 'display_name': '丰泽1栋'},
          {'id': '', 'display_name': 'ignored'},
        ],
      });
      expect(refs, hasLength(1));
      expect(refs.first.id, 'r1');
      expect(refs.first.label, '丰泽1栋');

      final lookups = RepairParser.parseLookupChoices({
        'data': [
          {'name': '1', 'display_name': '高'},
        ],
      });
      expect(lookups, hasLength(1));
      expect(lookups.first.id, '1');
      expect(lookups.first.label, '高');

      expect(RepairParser.parseDateToTimestamp(123456), 123456);
      expect(RepairParser.parseDateToTimestamp('2026/12/01'), isNotNull);
      expect(RepairParser.parseDateToTimestamp(''), isNull);
    });

    test('parseActionList, parseActivityLogs, parseAttachments', () {
      final actions = RepairParser.parseActionList([
        {'id': 'a1', 'name': 'cancel', 'display_name': '取消工单', 'possessor': 'n1'},
      ]);
      expect(actions, hasLength(1));
      expect(actions.first.isCancel, isTrue);

      final logs = RepairParser.parseActivityLogs([
        {
          'id': 'l1',
          'description': '已派单',
          'create_user': {'display_name': '管理员'},
          'create_time': 1700000000000,
        },
      ]);
      expect(logs, hasLength(1));
      expect(logs.first.userName, '管理员');

      final attachments = RepairParser.parseAttachments([
        {'id': 'f1', 'upload_file_name': 'photo.jpg', 'thumbnail': 'thumb/1.jpg'},
      ]);
      expect(attachments, hasLength(1));
      expect(attachments.first.downloadUrl, contains('id=f1'));
      expect(
        attachments.first.thumbnailUrl,
        'https://bxpt.hunau.edu.cn/relax/mobile/thumb/1.jpg',
      );
    });
  });
}
