import 'dart:convert';
import '../models/repair_models.dart';

/// Pure payload builders and response parsers for [RepairService].
class RepairParser {
  /// Builds the RPC method and parameter list for [RepairService.fetchOrders].
  static ({String method, List<dynamic> params}) buildOrdersQuery({
    required bool ongoing,
    required bool isDraft,
    required String userId,
    required int pageIndex,
    required int pageSize,
  }) {
    final String method;
    final List<String> attributes;
    final Map<String, dynamic> filter;
    final List<Map<String, String>> orders;

    if (isDraft) {
      method = '/v2/workorder/data/officePage';
      attributes = [
        'id',
        'type',
        'code',
        'service_catalog',
        'apply_user',
        'apply_description',
        'flow_status',
        'create_time',
        'classify',
        'dynamic_title',
        'start_time',
        'modify_time',
      ];
      filter = {
        'attribute': {
          'and': [
            {
              'simple': {
                'name': 'flow_status',
                'operator': 'eq',
                'value': 'NEW',
              },
            },
            {
              'simple': {
                'name': 'create_user',
                'operator': 'eq',
                'value': userId,
              },
            },
          ],
        },
        'query': '',
      };
      orders = [
        {'name': 'create_time', 'type': 'desc'},
      ];
    } else if (ongoing) {
      method = '/v2/service/portal/workorderData/ongoingPage';
      attributes = [
        'id',
        'type',
        'code',
        'service_catalog',
        'apply_user',
        'apply_description',
        'flow_status',
        'create_time',
        'start_time',
        'process',
        'process_instance_id',
        'classify',
        'dynamic_title',
      ];
      filter = {
        'attribute': {
          'and': [
            {
              'simple': {
                'name': 'id',
                'operator': 'in-lookup',
                'value': ['0', '1'],
              },
            },
            {
              'or': [
                {
                  'simple': {
                    'name': 'apply_user',
                    'operator': 'eq',
                    'value': userId,
                  },
                },
                {
                  'simple': {
                    'name': 'create_user',
                    'operator': 'eq',
                    'value': userId,
                  },
                },
              ],
            },
          ],
        },
        'query': '',
      };
      orders = [
        {'name': 'start_time', 'type': 'desc'},
      ];
    } else {
      method = '/v2/service/portal/workorderData/finishPage';
      attributes = [
        'id',
        'type',
        'code',
        'node_id',
        'node_name',
        'service_catalog',
        'apply_description',
        'flow_status',
        'start_time',
        'create_time',
        'close_time',
        'process',
        'process_instance_id',
        'classify',
        'dynamic_title',
      ];
      filter = {
        'attribute': {
          'and': [
            {
              'and': [
                {
                  'or': [
                    {
                      'simple': {
                        'name': 'flow_status',
                        'operator': 'ne',
                        'value': 'NEW',
                      },
                    },
                    {
                      'simple': {
                        'name': 'flow_status',
                        'operator': 'isnull',
                      },
                    },
                  ],
                },
                {
                  'simple': {
                    'name': 'apply_user',
                    'operator': 'eq',
                    'value': userId,
                  },
                },
              ],
            },
            {
              'simple': {'name': 'close_time', 'operator': 'isnotnull'},
            },
          ],
        },
        'query': '',
      };
      orders = [
        {'name': 'start_time', 'type': 'desc'},
      ];
    }

    return (
      method: method,
      params: [
        '37ea4a70-af77-4c1a-9422-7582afc0de41',
        {
          'attributes': attributes,
          'filter': filter,
          'orders': orders,
          'pageSize': '$pageSize',
          'pageIndex': '$pageIndex',
        },
      ],
    );
  }

  /// Parses an order list RPC response into [RepairOrder] instances.
  static List<RepairOrder> parseOrderList(dynamic result) {
    final data = result is Map ? result['data'] : null;
    if (data is! List) return [];
    return data
        .whereType<Map>()
        .map((e) => RepairOrder.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  /// Parses form metadata, fields, actions, and initial values into [RepairFormSession].
  static RepairFormSession parseFormSession({
    required RepairCatalog catalog,
    required dynamic instanceId,
    required dynamic detail,
    required dynamic formResult,
    required dynamic actions,
    required String nodeId,
    required String uid,
    required String realName,
    required String username,
  }) {
    final form =
        formResult is List && formResult.isNotEmpty ? formResult.first : null;
    Map<String, dynamic> construct = <String, dynamic>{};
    if (form is Map) {
      final rawConstruct = form['constructData'];
      if (rawConstruct is Map<String, dynamic>) {
        construct = rawConstruct;
      } else if (rawConstruct is Map) {
        construct = rawConstruct.cast<String, dynamic>();
      } else if (rawConstruct is String && rawConstruct.trim().isNotEmpty) {
        try {
          final decoded = jsonDecode(rawConstruct);
          if (decoded is Map<String, dynamic>) {
            construct = decoded;
          } else if (decoded is Map) {
            construct = decoded.cast<String, dynamic>();
          }
        } catch (_) {}
      }
    }

    final detailType = detail is Map && detail['type'] is Map
        ? (detail['type'] as Map)['id']
        : '';
    final ciType = '${construct['ciType'] ?? detailType}';
    final components = construct['components'] is List
        ? construct['components'] as List
        : <dynamic>[];
    final fields = <RepairField>[];

    for (final item in components) {
      if (item is! Map) continue;
      final editor = '${item['editor'] ?? ''}';
      final name = '${item['name'] ?? ''}';
      if (name.isEmpty || editor == 'group' || editor == 'label') continue;
      final validate =
          item['validate'] is Map ? item['validate'] as Map : const {};
      fields.add(
        RepairField(
          name: name,
          label: '${item['label'] ?? name}',
          editor: editor,
          required: item['required'] == true || validate['required'] == true,
          hidden: item['hidden'] == true,
          readonly: item['readonly'] == true,
          referenceType: item['referenceType']?.toString(),
          reference: item['reference']?.toString(),
          raw: item.cast<String, dynamic>(),
        ),
      );
    }

    final actionList = actions is List ? actions : const [];
    final submit = actionList.whereType<Map>().firstWhere(
          (a) => '${a['name']}' == '提交' || '${a['display_name']}' == '提交',
          orElse: () => <String, dynamic>{'id': ''},
        );
    final draft = actionList.whereType<Map>().firstWhere(
          (a) =>
              '${a['name']}'.contains('草稿') ||
              '${a['display_name']}'.contains('草稿'),
          orElse: () => <String, dynamic>{'id': ''},
        );
    final rule =
        construct['rules'] is List && (construct['rules'] as List).isNotEmpty
            ? '${(construct['rules'] as List).first['rule_id']}'
            : null;
    final initial = <String, dynamic>{
      'id': '$instanceId',
      'type': ciType,
      'source': 'mobile',
      'priority_group': '2',
      'apply_user': uid,
      'xm': realName,
      'xgh': username,
    };

    return RepairFormSession(
      catalog: catalog,
      instanceId: '$instanceId',
      ciType: ciType,
      nodeId: nodeId,
      submitActionId: '${submit['id'] ?? ''}',
      saveDraftActionId:
          '${draft['id'] ?? ''}'.isNotEmpty ? '${draft['id']}' : null,
      formRuleId: rule,
      fields: fields,
      initialValues: initial,
    );
  }

  /// Merges draft order values into an existing [RepairFormSession].
  static RepairFormSession buildDraftSession({
    required RepairFormSession session,
    required RepairOrder order,
    required Map<String, dynamic> draftData,
  }) {
    final existingValues = <String, dynamic>{
      ...session.initialValues,
      ...order.raw,
      ...draftData,
      'id': order.id,
      if (draftData['wtmsh'] != null)
        'wtmsh': draftData['wtmsh']
      else if (order.description.isNotEmpty)
        'wtmsh': order.description,
      if (draftData['bchshm'] != null)
        'bchshm': draftData['bchshm']
      else if (order.supplement.isNotEmpty)
        'bchshm': order.supplement,
    };
    return RepairFormSession(
      catalog: session.catalog,
      instanceId: order.id,
      ciType: session.ciType,
      nodeId: session.nodeId,
      submitActionId: session.submitActionId,
      saveDraftActionId: session.saveDraftActionId,
      formRuleId: session.formRuleId,
      fields: session.fields,
      initialValues: existingValues,
    );
  }

  /// Parses CMDB reference choices from a `ci/page` or `ci/list` response.
  static List<RepairChoice> parseReferenceChoices(dynamic result) {
    List list = [];
    if (result is Map && result['data'] is List) {
      list = result['data'] as List;
    } else if (result is List) {
      list = result;
    }

    return list
        .whereType<Map>()
        .map(
          (e) => RepairChoice(
            '${e['id'] ?? ''}',
            '${e['display_name'] ?? e['name'] ?? ''}',
          ),
        )
        .where((e) => e.id.isNotEmpty && e.label.isNotEmpty)
        .take(100)
        .toList();
  }

  /// Parses CMDB meta lookup choices.
  static List<RepairChoice> parseLookupChoices(dynamic result) {
    final data = result is Map ? result['data'] : null;
    if (data is! List) return [];
    return data
        .whereType<Map>()
        .map(
          (e) => RepairChoice(
            '${e['name'] ?? e['id']}',
            '${e['display_name'] ?? e['name'] ?? ''}',
          ),
        )
        .toList();
  }

  /// Parses various date representations into epoch milliseconds.
  static int? parseDateToTimestamp(dynamic val) {
    if (val == null) return null;
    if (val is int) return val;
    if (val is num) return val.toInt();
    if (val is DateTime) return val.millisecondsSinceEpoch;
    final str = val.toString().trim();
    if (str.isEmpty) return null;
    final asInt = int.tryParse(str);
    if (asInt != null) return asInt;

    final parts = str.split(RegExp(r'[/ -]'));
    if (parts.length >= 3) {
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final d = int.tryParse(parts[2]);
      if (y != null && m != null && d != null) {
        int hour = 0;
        int minute = 0;
        int second = 0;
        if (parts.length >= 4) hour = int.tryParse(parts[3]) ?? 0;
        if (parts.length >= 5) minute = int.tryParse(parts[4]) ?? 0;
        if (parts.length >= 6) second = int.tryParse(parts[5]) ?? 0;
        return DateTime(y, m, d, hour, minute, second).millisecondsSinceEpoch;
      }
    }
    final iso = str.replaceAll('/', '-');
    final dt = DateTime.tryParse(iso);
    if (dt != null) return dt.millisecondsSinceEpoch;
    return null;
  }

  /// Builds the sanitized RPC params for submitting or saving a repair form.
  static List<dynamic> buildSubmitParams(
    RepairFormSession session,
    Map<String, dynamic> values, {
    required bool isDraft,
  }) {
    final actionId = isDraft
        ? (session.saveDraftActionId ?? session.submitActionId)
        : session.submitActionId;

    final data = {...session.initialValues};
    for (final field in session.fields) {
      data.putIfAbsent(field.name, () => field.isUpload ? 0 : null);
    }
    data.addAll(values);

    final dateFieldNames = {
      for (final f in session.fields)
        if (f.isDate) f.name,
    };

    final sanitizedData = <String, dynamic>{};
    for (final entry in data.entries) {
      final key = entry.key;
      final val = entry.value;

      if (dateFieldNames.contains(key) ||
          key == 'yyrq' ||
          key.toLowerCase().contains('date')) {
        if (val == null || (val is String && val.trim().isEmpty)) {
          sanitizedData[key] = null;
        } else {
          sanitizedData[key] = parseDateToTimestamp(val) ?? val;
        }
        continue;
      }

      if (val is Map && val.containsKey('id') && val['id'] is String) {
        sanitizedData[key] = val['id'];
      } else {
        sanitizedData[key] = val;
      }
    }

    return [
      actionId,
      [
        {
          'id': session.instanceId,
          'type': session.ciType,
          'node': session.nodeId,
        },
        sanitizedData,
        {'service_catalog': session.catalog.id},
      ],
      if (session.formRuleId != null) [session.formRuleId],
    ];
  }

  /// Builds the RPC params for executing an action on an existing [RepairOrder].
  static List<dynamic> buildExecuteActionParams({
    required RepairOrder order,
    required RepairAction action,
    required String realName,
    required String username,
    Map<String, dynamic>? extraValues,
  }) {
    final typeId = extractOrderTypeId(order);
    final catalogId = order.raw['service_catalog'] is Map
        ? '${(order.raw['service_catalog'] as Map)['id'] ?? ''}'
        : '${order.raw['service_catalog'] ?? ''}';

    final dataPayload = <String, dynamic>{
      'id': order.id,
      'type': typeId,
      'source': 'mobile',
      'priority_group': order.raw['priority_group'] is Map
          ? (order.raw['priority_group'] as Map)['name'] ?? '2'
          : '${order.raw['priority_group'] ?? '2'}',
      'xm': order.applicant.isNotEmpty ? order.applicant : realName,
      'xgh': order.raw['xgh'] ?? username,
      'lxfs': order.phone,
      if (order.description.isNotEmpty) 'wtmsh': order.description,
      if (order.supplement.isNotEmpty) 'bchshm': order.supplement,
      ...?extraValues,
    };

    final node = action.possessorNode.isNotEmpty
        ? action.possessorNode
        : '${order.raw['node_id'] ?? order.statusId}';

    return [
      action.id,
      [
        {
          'id': order.id,
          'type': typeId,
          'node': node,
        },
        dataPayload,
        {
          'service_catalog': catalogId,
        },
      ],
      [],
    ];
  }

  /// Extracts the workorder type ID from a [RepairOrder].
  static String extractOrderTypeId(
    RepairOrder order, {
    String fallback = '',
  }) {
    return order.raw['type'] is Map
        ? '${(order.raw['type'] as Map)['id'] ?? ''}'
        : '${order.raw['type'] ?? order.raw['workorder_type'] ?? fallback}';
  }

  static List<RepairAction> parseActionList(dynamic res) {
    if (res is! List) return [];
    return res
        .whereType<Map>()
        .map((e) => RepairAction.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  static List<RepairActivityLog> parseActivityLogs(dynamic res) {
    if (res is! List) return [];
    return res
        .whereType<Map>()
        .map((e) => RepairActivityLog.fromJson(e.cast<String, dynamic>()))
        .toList();
  }

  static List<RepairAttachment> parseAttachments(dynamic res) {
    if (res is! List) return [];
    return res
        .whereType<Map>()
        .map((e) => RepairAttachment.fromJson(e.cast<String, dynamic>()))
        .toList();
  }
}
