import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/cookie_manager.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/state/session_lifecycle_registry.dart';
import '../models/repair_models.dart';
import 'repair_catalogs.dart';
import 'repair_parser.dart';
import 'repair_rpc_client.dart';

final repairServiceProvider = Provider<RepairService>((ref) => RepairService(
      const AuthState.initial(),
      authGetter: () => ref.read(authStateProvider),
      dioClient: ref.watch(dioClientProvider),
      cookieManager: ref.watch(appCookieManagerProvider),
      reauthenticate: ref.read(sessionAuthGatewayProvider).silentLogin,
    ));

class RepairException implements Exception {
  final String message;
  final int? code;
  const RepairException(this.message, {this.code});

  bool get isUnauthorized =>
      code == 401 ||
      code == 403 ||
      message.contains('未登录') ||
      message.contains('not login') ||
      message.contains('未授权') ||
      message.contains('凭证交换失败') ||
      message.contains('会话已过期') ||
      message.contains('会话已失效');

  @override
  String toString() => message;
}

class RepairService {
  static const baseUrl = RepairRpcClient.baseUrl;
  static const catalogs = RepairCatalogs.catalogs;

  final AuthState Function()? _authGetter;
  final AuthState _auth;
  AuthState get auth => _authGetter != null ? _authGetter!() : _auth;
  final RepairRpcClient _rpcClient;

  RepairService(
    AuthState auth, {
    AuthState Function()? authGetter,
    Dio? dio,
    DioClient? dioClient,
    AppCookieManager? cookieManager,
    Future<void> Function()? reauthenticate,
  })  : _auth = auth,
        _authGetter = authGetter,
        _rpcClient = RepairRpcClient(
          dio: dio,
          dioClient: dioClient,
          cookieManager: cookieManager,
          reauthenticate: reauthenticate,
        );

  String get _uid => _rpcClient.bxptUserId ?? auth.uid ?? '';
  String? get bxptUserId => _rpcClient.bxptUserId;

  static RepairCatalog resolveCatalog(RepairOrder order) =>
      RepairCatalogs.resolveCatalog(order);

  static int? parseDateToTimestamp(dynamic val) =>
      RepairParser.parseDateToTimestamp(val);

  void invalidateSession() => _rpcClient.invalidateSession();

  /// Fetches authenticated image bytes from the repair platform.
  /// Returns `null` if the response is empty, non-200, or not an image payload.
  Future<Uint8List?> fetchAuthenticatedImageBytes(String url) async {
    final res = await _rpcClient.dio.get<List<int>>(
      url,
      options: Options(
        responseType: ResponseType.bytes,
        headers: const {
          'Referer': '$baseUrl/relax/mobile/index.html',
        },
      ),
    );
    final data = res.data;
    if (data == null || data.isEmpty) {
      return null;
    }
    final contentType = res.headers.value(HttpHeaders.contentTypeHeader) ?? '';
    if (res.statusCode != 200 ||
        (!contentType.toLowerCase().startsWith('image/') &&
            !contentType.toLowerCase().startsWith('application/octet-stream') &&
            contentType.isNotEmpty)) {
      return null;
    }
    return Uint8List.fromList(data);
  }

  Future<List<RepairOrder>> fetchOrders({
    required bool ongoing,
    bool isDraft = false,
    int pageIndex = 1,
    int pageSize = 10,
  }) async {
    await _rpcClient.ensureSession();
    final userId = _rpcClient.bxptUserId ?? auth.uid ?? '';
    final query = RepairParser.buildOrdersQuery(
      ongoing: ongoing,
      isDraft: isDraft,
      userId: userId,
      pageIndex: pageIndex,
      pageSize: pageSize,
    );
    final result = await _rpcClient.rpc(query.method, query.params);
    return RepairParser.parseOrderList(result);
  }

  Future<RepairFormSession> loadForm(RepairCatalog catalog) async {
    final instanceId = await _rpcClient.rpc('/v2/cmdb/ci/id', []);
    final detail = await _rpcClient.rpc(
      '/v2/workorder/serviceitem/card/getMobileCatalogById',
      [catalog.id],
    );
    final formResult = await _rpcClient.rpc(
      '/v2/workorder/view/form/getNotRelationOrderForm',
      [
        catalog.id,
        'apply',
        {
          'create_user': null,
          'id': '$instanceId',
          'service_catalog': catalog.id,
        },
      ],
    );
    final actions = await _rpcClient.rpc('/v2/workorder/action/list', [
      await _rpcClient.rpc(
        '/v2/workorder/orderConfig/getNodeByServiceCatalog',
        [catalog.id],
      ),
      '',
    ]);
    final nodeId =
        '${await _rpcClient.rpc('/v2/workorder/orderConfig/getNodeByServiceCatalog', [
          catalog.id,
        ])}';
    return RepairParser.parseFormSession(
      catalog: catalog,
      instanceId: instanceId,
      detail: detail,
      formResult: formResult,
      actions: actions,
      nodeId: nodeId,
      uid: _uid,
      realName: auth.realName ?? '',
      username: auth.username ?? '',
    );
  }

  Future<RepairFormSession> loadDraftForm(RepairOrder order) async {
    final catalog = resolveCatalog(order);
    final session = await loadForm(catalog);
    final typeId = RepairParser.extractOrderTypeId(
      order,
      fallback: session.ciType,
    );

    Map<String, dynamic> draftData = {};
    if (order.id.isNotEmpty) {
      try {
        final res = await _rpcClient.rpc('/v2/workorder/data/getById', [
          typeId.isNotEmpty ? typeId : session.ciType,
          order.id,
        ]);
        if (res is Map) {
          draftData = res.cast<String, dynamic>();
        }
      } catch (_) {}
    }

    return RepairParser.buildDraftSession(
      session: session,
      order: order,
      draftData: draftData,
    );
  }

  Future<List<RepairChoice>> references(String type, {String query = ''}) async {
    dynamic result;
    try {
      result = await _rpcClient.rpc('/v2/cmdb/ci/page', [
        type,
        {
          'pageSize': 100,
          'pageIndex': 1,
          'orders': [
            {'name': 'display_name', 'type': 'asc'},
          ],
          'filter': {'query': query},
        },
      ]);
    } catch (_) {
      try {
        result = await _rpcClient.rpc('/v2/cmdb/ci/list', [
          type,
          {
            'attributes': ['id', 'display_name', 'name'],
            'orders': [
              {'name': 'display_name', 'type': 'asc'},
            ],
            'filter': {},
          },
        ]);
      } catch (_) {
        return [];
      }
    }

    return RepairParser.parseReferenceChoices(result);
  }

  Future<List<RepairChoice>> lookup(
    String lookupType, {
    List<String>? notInNames,
  }) async {
    try {
      final andList = <Map<String, dynamic>>[
        {
          'simple': {
            'name': 'lookup_type',
            'operator': 'eq',
            'value': lookupType,
          },
        },
        if (notInNames != null && notInNames.isNotEmpty)
          {
            'simple': {
              'name': 'name',
              'operator': 'notin',
              'value': notInNames,
            },
          },
      ];

      final result = await _rpcClient.rpc('/v2/cmdb/meta/lookup/page', [
        {
          'orders': [
            {'name': 'index', 'type': 'asc'},
          ],
          'filter': {
            'attribute': {
              'and': andList,
            },
            'query': '',
          },
          'pageSize': 20,
          'pageIndex': 1,
        },
      ]);
      return RepairParser.parseLookupChoices(result);
    } catch (_) {
      return [];
    }
  }

  Future<String> submit(
    RepairFormSession session,
    Map<String, dynamic> values, {
    bool isDraft = false,
  }) async {
    final params = RepairParser.buildSubmitParams(
      session,
      values,
      isDraft: isDraft,
    );
    final result = await _rpcClient.rpc(
      '/v2/workorder/action/executeWithValidate',
      params,
    );
    if (result is Map && result['state'] == true) return 'ok';
    throw RepairException(isDraft ? '保存草稿失败，请稍后重试' : '提交失败，请检查必填项后重试');
  }

  Future<RepairAttachment> uploadAttachment(
    RepairFormSession session,
    RepairField field,
    File file,
  ) {
    return _rpcClient.runWithSessionRetry(() async {
      final attachment = await _rpcClient.uploadAttachmentRaw(
        session: session,
        field: field,
        file: file,
      );

      // 记录节点上传附件活动日志并建立关联 (与 HAR 抓包中 Entry 12 & 13 一致)
      try {
        final user = auth.realName ?? '用户';
        final logRes = await _rpcClient.rpc('/v2/cmdb/ci/create', [
          {
            'type': '737fb2a0-a9a5-41fd-b36f-d32d604e2128',
            'create_user': _uid,
            'description':
                '$user在“开始“节点，上传附件\$\$"${attachment.fileName}"\$\$<<rpc?method=/v2/file/download&id=${attachment.id}>>',
          },
        ]);
        if (logRes != null) {
          final logId = '$logRes';
          await _rpcClient.rpc('/v2/cmdb/relation/create', [
            {
              'type': '42e2bb1d-2d74-4cc7-a53b-ba5413b14792',
              'source': session.instanceId,
              'destination': logId,
            },
          ]);
        }
      } catch (_) {}

      return attachment;
    });
  }

  Future<void> deleteAttachment(String fileId) async {
    await _rpcClient.ensureSession();
    try {
      await _rpcClient.rpc('/v2/file/deleteById', [fileId]);
    } catch (e) {
      throw RepairException('删除附件失败: $e');
    }
  }

  Future<List<RepairAttachment>> fetchDraftAttachments(
    String instanceId,
    String fieldName,
  ) async {
    await _rpcClient.ensureSession();
    try {
      final res = await _rpcClient.rpc('/v2/file/list', [
        {
          'filter': {
            'attribute': {
              'simple': {
                'name': 'instance',
                'operator': 'eq',
                'value': '$instanceId-$fieldName',
              },
            },
          },
          'orders': [
            {'name': 'create_time', 'type': 'asc'},
          ],
        },
      ]);
      return RepairParser.parseAttachments(res);
    } catch (_) {}
    return [];
  }

  Future<RepairOrder> fetchOrderDetail(RepairOrder order) async {
    await _rpcClient.ensureSession();

    final typeId = RepairParser.extractOrderTypeId(order);

    Map<String, dynamic> detailMap = {};
    try {
      final res =
          await _rpcClient.rpc('/v2/workorder/data/getById', [typeId, order.id]);
      if (res is Map) {
        detailMap = res.cast<String, dynamic>();
      }
    } catch (_) {}

    String? nodeId;
    try {
      final res = await _rpcClient.rpc(
        '/v2/workorder/orderConfig/getNodeByOrder',
        [order.id],
      );
      if (res != null) {
        nodeId = '$res';
      }
    } catch (_) {}

    List<RepairAction> actions = [];
    if (nodeId != null && nodeId.isNotEmpty) {
      try {
        final res =
            await _rpcClient.rpc('/v2/workorder/action/list', [nodeId, order.id]);
        actions = RepairParser.parseActionList(res);
      } catch (_) {}
    }

    List<RepairActivityLog> logs = [];
    try {
      final res = await _rpcClient.rpc('/v2/cmdb/ci/list', [
        '737fb2a0-a9a5-41fd-b36f-d32d604e2128',
        {
          'filter': {
            'relation': [
              {
                'ids': [order.id],
                'relationType': '42e2bb1d-2d74-4cc7-a53b-ba5413b14792',
                'type': 'oneof',
              },
            ],
          },
          'orders': [
            {'name': 'create_time', 'type': 'desc'},
          ],
        },
      ]);
      logs = RepairParser.parseActivityLogs(res);
    } catch (_) {}

    List<RepairAttachment> attachments = [];
    try {
      final res = await _rpcClient.rpc('/v2/file/list', [
        {
          'filter': {
            'attribute': {
              'simple': {
                'name': 'instance',
                'operator': 'eq',
                'value': '${order.id}-scwttp',
              },
            },
          },
          'orders': [
            {'name': 'create_time', 'type': 'desc'},
          ],
        },
      ]);
      attachments = RepairParser.parseAttachments(res);
    } catch (_) {}

    final merged = {
      ...order.raw,
      ...detailMap,
      if (nodeId != null) 'node_id': nodeId,
    };

    return RepairOrder.fromJson(
      merged,
      logs: logs,
      attachments: attachments,
      actions: actions,
    );
  }

  Future<RepairOrder> fetchOrderDetailById(String orderId) async {
    final allOrders = await Future.wait([
      fetchOrders(ongoing: true),
      fetchOrders(ongoing: false),
      fetchOrders(ongoing: false, isDraft: true),
    ]);
    final matched = allOrders
        .expand((x) => x)
        .where((o) => o.id == orderId || o.code == orderId)
        .firstOrNull;

    final target = matched ??
        RepairOrder(
          id: orderId,
          code: orderId,
          title: '',
          description: '',
          catalog: '',
          status: '',
          statusId: '',
          createdAt: null,
          closedAt: null,
          department: '',
        );

    return fetchOrderDetail(target);
  }

  Future<bool> executeAction(
    RepairOrder order,
    RepairAction action, {
    Map<String, dynamic>? extraValues,
  }) async {
    await _rpcClient.ensureSession();

    final params = RepairParser.buildExecuteActionParams(
      order: order,
      action: action,
      realName: auth.realName ?? '',
      username: auth.username ?? '',
      extraValues: extraValues,
    );

    final result = await _rpcClient.rpc(
      '/v2/workorder/action/executeWithValidate',
      params,
    );
    if (result is Map && result['state'] == true) {
      return true;
    }
    final msg = result is Map && result['error'] != null
        ? '${result['error']}'
        : '操作执行失败，请稍后重试';
    throw RepairException(msg);
  }

  Future<bool> cancelOrder(RepairOrder order, {RepairAction? action}) async {
    final act = action ??
        order.actions.firstWhere(
          (a) => a.isCancel,
          orElse: () => throw const RepairException('当前环节不支持取消报修'),
        );
    return executeAction(order, act);
  }
}
