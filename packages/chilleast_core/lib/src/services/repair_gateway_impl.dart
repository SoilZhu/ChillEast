import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';

import '../contracts/campus_exception.dart';
import '../contracts/repair_gateway.dart';
import '../models/repair_models.dart';
import '../parsers/repair_parser.dart';
import '_single_flight.dart';
import 'repair_catalogs.dart';

/// Pure-Dart implementation of [RepairGateway] talking to `bxpt.hunau.edu.cn`.
class RepairGatewayImpl implements RepairGateway {
  RepairGatewayImpl({
    required Dio dio,
    String? Function()? getUid,
    String? Function()? getRealName,
    String? Function()? getUsername,
    Future<void> Function()? reauthenticate,
    Future<void> Function()? clearDomainCookies,
    String baseUrl = defaultBaseUrl,
    String ssoUrl = defaultSsoUrl,
  })  : _dio = dio,
        _getUid = getUid,
        _getRealName = getRealName,
        _getUsername = getUsername,
        _reauthenticate = reauthenticate,
        _clearDomainCookies = clearDomainCookies,
        _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
        _ssoUrl = ssoUrl;

  static const String defaultBaseUrl = 'https://bxpt.hunau.edu.cn';
  static const String defaultSsoUrl =
      'https://sso.hunau.edu.cn/cas/login?service=http%3A%2F%2Fbxpt.hunau.edu.cn%2Frelax%2Fsso%2Fcas%2Flogin';
  static const catalogs = RepairCatalogs.catalogs;

  final Dio _dio;
  final String? Function()? _getUid;
  final String? Function()? _getRealName;
  final String? Function()? _getUsername;
  final Future<void> Function()? _reauthenticate;
  final Future<void> Function()? _clearDomainCookies;
  final String _baseUrl;
  final String _ssoUrl;

  String? _bxptUserId;

  @override
  String? get bxptUserId => _bxptUserId;

  String get _uid => _bxptUserId ?? _getUid?.call() ?? '';
  String get _realName => _getRealName?.call() ?? '';
  String get _username => _getUsername?.call() ?? '';

  late final SingleFlightCoordinator _sessionCoordinator =
      SingleFlightCoordinator(
    establishSession: ({required bool force}) =>
        _establishRepairSession(skipReuse: force),
    onInvalidate: () => _bxptUserId = null,
  );

  @override
  void invalidateSession() => _sessionCoordinator.reset();

  Future<void> ensureSession({bool force = false}) =>
      _sessionCoordinator.ensureSession(force: force);

  Future<dynamic> rpc(String path, dynamic params) => _rpc(path, params);

  Future<dynamic> rpcRaw(
    String path,
    dynamic params, {
    bool batch = false,
  }) =>
      _rpcRaw(path, params, batch: batch);

  static String computeStamp(dynamic payload, int timestamp) {
    final rawStamp = 'jsonrpc: ${jsonEncode(payload)}';
    final hash = md5.convert(utf8.encode(rawStamp)).toString();
    return hash + timestamp.toRadixString(16);
  }

  static bool _isUnauthorizedError(Object e) {
    if (e is SessionExpiredException || e is AuthorizationException) {
      return true;
    }
    if (e is CampusException) {
      final code = e.code;
      final msg = e.message;
      return code == '401' ||
          code == '403' ||
          msg.contains('未登录') ||
          msg.contains('not login') ||
          msg.contains('未授权') ||
          msg.contains('凭证交换失败') ||
          msg.contains('会话已过期') ||
          msg.contains('会话已失效');
    }
    return false;
  }

  Future<void> _establishRepairSession({bool skipReuse = false}) async {
    if (!skipReuse) {
      try {
        final identity = await _rpcRaw('/v2/login/isAuthenticated', null);
        if (identity is Map && identity['id'] != null) {
          _bxptUserId = identity['id']?.toString();
          return;
        }
      } catch (_) {}
    }

    try {
      await _clearDomainCookies?.call();
    } catch (_) {}

    await _exchangeCasTicket();

    try {
      final identity = await _rpcRaw('/v2/login/isAuthenticated', null);
      if (identity is Map && identity['id'] != null) {
        _bxptUserId = identity['id']?.toString();
        return;
      }
    } catch (_) {}

    final reauthenticate = _reauthenticate;
    if (reauthenticate != null) {
      try {
        await reauthenticate();
        try {
          await _clearDomainCookies?.call();
        } catch (_) {}
        await _exchangeCasTicket();
        final refreshedIdentity =
            await _rpcRaw('/v2/login/isAuthenticated', null);
        if (refreshedIdentity is Map && refreshedIdentity['id'] != null) {
          _bxptUserId = refreshedIdentity['id']?.toString();
          return;
        }
      } catch (_) {}
    }

    throw const SessionExpiredException(
      '报修平台登录凭证交换失败，请返回个人中心重新登录后重试',
      '401',
    );
  }

  Future<void> _exchangeCasTicket() async {
    var current = Uri.parse(_ssoUrl);
    final baseHost = Uri.parse(_baseUrl).host;
    for (var i = 0; i < 8; i++) {
      final response = await _dio.getUri<dynamic>(
        current,
        options: Options(
          responseType: ResponseType.plain,
          followRedirects: false,
          validateStatus: (status) => status != null && status < 500,
          receiveTimeout: const Duration(seconds: 25),
          headers: const {
            'Accept':
                'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
          },
        ),
      );
      final location = response.headers.value('location');
      if (location == null || location.isEmpty) break;
      var next = current.resolve(location);
      if (next.host == baseHost && next.scheme == 'http') {
        next = next.replace(scheme: 'https');
      }
      if (next == current) break;
      current = next;
    }
  }

  Future<dynamic> _rpc(String path, dynamic params) {
    return _sessionCoordinator.runWithSessionRetry(
      () => _rpcRaw(path, params),
      shouldRetryError: _isUnauthorizedError,
    );
  }

  Future<dynamic> _rpcRaw(
    String path,
    dynamic params, {
    bool batch = false,
  }) async {
    final payload = batch
        ? params
        : {'jsonrpc': '2.0', 'method': path, 'id': '1', 'params': params};
    final now = DateTime.now().millisecondsSinceEpoch;
    final stamp = computeStamp(payload, now);
    final response = await _dio.post<dynamic>(
      '$_baseUrl/relax/mobile/rpc',
      queryParameters: {'p': path, 't': now},
      data: payload,
      options: Options(
        contentType: Headers.jsonContentType,
        responseType: ResponseType.plain,
        receiveTimeout: const Duration(seconds: 25),
        headers: {
          'Origin': _baseUrl,
          'Referer': '$_baseUrl/relax/mobile/index.html',
          'X-Requested-With': 'XMLHttpRequest',
          'X-User-Lang': 'zh-CN',
          'X-SR-A': stamp,
          'Accept': '*/*',
        },
      ),
    );

    dynamic body = response.data;
    if (body is String) {
      try {
        body = jsonDecode(body);
      } catch (_) {
        try {
          body = jsonDecode(utf8.decode(base64Decode(body)));
        } catch (_) {}
      }
    }
    if (body is List) {
      return body.map((e) => e is Map ? e['result'] : e).toList();
    }
    if (body is! Map) {
      if (response.statusCode == 401 ||
          response.statusCode == 302 ||
          (response.data is String &&
              ((response.data as String).contains('cas/login') ||
                  (response.data as String).contains('<html')))) {
        throw const SessionExpiredException('报修会话已过期，请重新登录', '401');
      }
      throw const UpstreamChangedException('报修平台暂时不可用，请稍后重试');
    }
    if (body['error'] != null) {
      final err = body['error'];
      final errCode = err is Map && err['code'] != null
          ? '${err['code']}'
          : (response.statusCode == 401 ? '401' : null);
      final msg = err is Map
          ? (err['message'] ?? err['data'] ?? '').toString()
          : err.toString();
      if (errCode == '401' || errCode == '403') {
        throw SessionExpiredException(
          msg.isNotEmpty ? '报修服务异常: $msg' : '报修会话已过期，请重新登录',
          errCode,
        );
      }
      throw CampusException(
        msg.isNotEmpty ? '报修服务异常: $msg' : '报修平台暂时不可用，请稍后重试',
        code: errCode,
      );
    }
    return body['result'];
  }

  @override
  Future<Uint8List?> fetchAuthenticatedImageBytes(String url) async {
    final res = await _dio.get<List<int>>(
      url,
      options: Options(
        responseType: ResponseType.bytes,
        headers: {
          'Referer': '$_baseUrl/relax/mobile/index.html',
        },
      ),
    );
    final data = res.data;
    if (data == null || data.isEmpty) return null;
    final contentType = res.headers.value('content-type') ?? '';
    if (res.statusCode != 200 ||
        (!contentType.toLowerCase().startsWith('image/') &&
            !contentType.toLowerCase().startsWith('application/octet-stream') &&
            contentType.isNotEmpty)) {
      return null;
    }
    return Uint8List.fromList(data);
  }

  @override
  Future<List<RepairOrder>> fetchOrders({
    required bool ongoing,
    bool isDraft = false,
    int pageIndex = 1,
    int pageSize = 10,
  }) async {
    await _sessionCoordinator.ensureSession();
    final query = RepairParser.buildOrdersQuery(
      ongoing: ongoing,
      isDraft: isDraft,
      userId: _uid,
      pageIndex: pageIndex,
      pageSize: pageSize,
    );
    final result = await _rpc(query.method, query.params);
    return RepairParser.parseOrderList(result);
  }

  @override
  Future<RepairFormSession> loadForm(RepairCatalog catalog) async {
    final instanceId = await _rpc('/v2/cmdb/ci/id', const <dynamic>[]);
    final detail = await _rpc(
      '/v2/workorder/serviceitem/card/getMobileCatalogById',
      [catalog.id],
    );
    final formResult = await _rpc(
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
    final nodeId =
        '${await _rpc('/v2/workorder/orderConfig/getNodeByServiceCatalog', [
          catalog.id,
        ])}';
    final actions = await _rpc('/v2/workorder/action/list', [nodeId, '']);
    return RepairParser.parseFormSession(
      catalog: catalog,
      instanceId: instanceId,
      detail: detail,
      formResult: formResult,
      actions: actions,
      nodeId: nodeId,
      uid: _uid,
      realName: _realName,
      username: _username,
    );
  }

  @override
  Future<RepairFormSession> loadDraftForm(RepairOrder order) async {
    final catalog = RepairCatalogs.resolveCatalog(order);
    final session = await loadForm(catalog);
    final typeId = RepairParser.extractOrderTypeId(
      order,
      fallback: session.ciType,
    );

    var draftData = <String, dynamic>{};
    if (order.id.isNotEmpty) {
      try {
        final res = await _rpc('/v2/workorder/data/getById', [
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

  @override
  Future<List<RepairChoice>> references(String type, {String query = ''}) async {
    dynamic result;
    try {
      result = await _rpc('/v2/cmdb/ci/page', [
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
        result = await _rpc('/v2/cmdb/ci/list', [
          type,
          {
            'attributes': ['id', 'display_name', 'name'],
            'orders': [
              {'name': 'display_name', 'type': 'asc'},
            ],
            'filter': <String, dynamic>{},
          },
        ]);
      } catch (_) {
        return const [];
      }
    }

    return RepairParser.parseReferenceChoices(result);
  }

  @override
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

      final result = await _rpc('/v2/cmdb/meta/lookup/page', [
        {
          'orders': [
            {'name': 'index', 'type': 'asc'},
          ],
          'filter': {
            'attribute': {'and': andList},
            'query': '',
          },
          'pageSize': 20,
          'pageIndex': 1,
        },
      ]);
      return RepairParser.parseLookupChoices(result);
    } catch (_) {
      return const [];
    }
  }

  @override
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
    final result = await _rpc(
      '/v2/workorder/action/executeWithValidate',
      params,
    );
    if (result is Map && result['state'] == true) return 'ok';
    throw CampusException(isDraft ? '保存草稿失败，请稍后重试' : '提交失败，请检查必填项后重试');
  }

  @override
  Future<RepairAttachment> uploadAttachment(
    RepairFormSession session,
    RepairField field, {
    required List<int> bytes,
    required String fileName,
  }) {
    return _sessionCoordinator.runWithSessionRetry(
      () async {
        final instance = '${session.instanceId}-${field.name}';
        final formData = FormData.fromMap({
          'uploadFile': MultipartFile.fromBytes(bytes, filename: fileName),
          'fileName': 'uploadFile',
          'subsystem': 'eui',
          'instance': instance,
        });

        final tm = DateTime.now().millisecondsSinceEpoch;
        final response = await _dio.post<dynamic>(
          '$_baseUrl/relax/mobile/rpc?tm=$tm&method=/v2/file/upload',
          data: formData,
          options: Options(
            headers: {
              'Origin': _baseUrl,
              'Referer': '$_baseUrl/relax/mobile/index.html',
              'X-Requested-With': 'XMLHttpRequest',
            },
          ),
        );

        dynamic resData = response.data;
        if (resData is String) {
          try {
            resData = jsonDecode(resData);
          } catch (_) {}
        }

        if (resData is! Map) {
          if (response.statusCode == 401 ||
              response.statusCode == 302 ||
              (response.data is String &&
                  ((response.data as String).contains('cas/login') ||
                      (response.data as String).contains('<html')))) {
            throw const SessionExpiredException('报修会话已过期，请重新登录', '401');
          }
          throw const UpstreamChangedException('上传附件失败，服务器未返回有效数据');
        }
        if (resData['error'] != null) {
          final err = resData['error'];
          final errCode = err is Map && err['code'] != null
              ? '${err['code']}'
              : (response.statusCode == 401 ? '401' : null);
          final msg = err is Map
              ? (err['message'] ?? err['data'] ?? '').toString()
              : err.toString();
          throw CampusException(
            msg.isNotEmpty ? '上传附件失败: $msg' : '上传附件失败，服务器未返回有效数据',
            code: errCode,
          );
        }

        final attachment =
            RepairAttachment.fromJson(resData.cast<String, dynamic>());

        try {
          final user = _realName.isNotEmpty ? _realName : '用户';
          final logRes = await _rpc('/v2/cmdb/ci/create', [
            {
              'type': '737fb2a0-a9a5-41fd-b36f-d32d604e2128',
              'create_user': _uid,
              'description':
                  '$user在“开始“节点，上传附件\$\$"${attachment.fileName}"\$\$<<rpc?method=/v2/file/download&id=${attachment.id}>>',
            },
          ]);
          if (logRes != null) {
            await _rpc('/v2/cmdb/relation/create', [
              {
                'type': '42e2bb1d-2d74-4cc7-a53b-ba5413b14792',
                'source': session.instanceId,
                'destination': '$logRes',
              },
            ]);
          }
        } catch (_) {}

        return attachment;
      },
      shouldRetryError: _isUnauthorizedError,
    );
  }

  @override
  Future<void> deleteAttachment(String fileId) async {
    await _sessionCoordinator.ensureSession();
    try {
      await _rpc('/v2/file/deleteById', [fileId]);
    } catch (e, st) {
      if (e is CampusException) rethrow;
      throw CampusException('删除附件失败: $e', cause: e, stackTrace: st);
    }
  }

  @override
  Future<List<RepairAttachment>> fetchDraftAttachments(
    String instanceId,
    String fieldName,
  ) async {
    await _sessionCoordinator.ensureSession();
    try {
      final res = await _rpc('/v2/file/list', [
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
    return const [];
  }

  @override
  Future<RepairOrder> fetchOrderDetail(RepairOrder order) async {
    await _sessionCoordinator.ensureSession();

    final typeId = RepairParser.extractOrderTypeId(order);

    var detailMap = <String, dynamic>{};
    try {
      final res =
          await _rpc('/v2/workorder/data/getById', [typeId, order.id]);
      if (res is Map) {
        detailMap = res.cast<String, dynamic>();
      }
    } catch (_) {}

    String? nodeId;
    try {
      final res = await _rpc(
        '/v2/workorder/orderConfig/getNodeByOrder',
        [order.id],
      );
      if (res != null) {
        nodeId = '$res';
      }
    } catch (_) {}

    var actions = <RepairAction>[];
    if (nodeId != null && nodeId.isNotEmpty) {
      try {
        final res =
            await _rpc('/v2/workorder/action/list', [nodeId, order.id]);
        actions = RepairParser.parseActionList(res);
      } catch (_) {}
    }

    var logs = <RepairActivityLog>[];
    try {
      final res = await _rpc('/v2/cmdb/ci/list', [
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

    var attachments = <RepairAttachment>[];
    try {
      final res = await _rpc('/v2/file/list', [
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

  @override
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

  @override
  Future<bool> executeAction(
    RepairOrder order,
    RepairAction action, {
    Map<String, dynamic>? extraValues,
  }) async {
    await _sessionCoordinator.ensureSession();

    final params = RepairParser.buildExecuteActionParams(
      order: order,
      action: action,
      realName: _realName,
      username: _username,
      extraValues: extraValues,
    );

    final result = await _rpc(
      '/v2/workorder/action/executeWithValidate',
      params,
    );
    if (result is Map && result['state'] == true) return true;
    final msg = result is Map && result['error'] != null
        ? '${result['error']}'
        : '操作执行失败，请稍后重试';
    throw CampusException(msg);
  }

  @override
  Future<bool> cancelOrder(RepairOrder order, {RepairAction? action}) async {
    final act = action ??
        order.actions.firstWhere(
          (a) => a.isCancel,
          orElse: () => throw const CampusException('当前环节不支持取消报修'),
        );
    return executeAction(order, act);
  }
}
