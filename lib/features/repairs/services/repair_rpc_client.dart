import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/network/cookie_manager.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/network/single_flight_session_coordinator.dart';
import '../models/repair_models.dart';
import 'repair_service.dart';

/// Low-level HTTP/CAS session and JSON-RPC transport for the repair platform.
class RepairRpcClient {
  static const baseUrl = 'https://bxpt.hunau.edu.cn';

  final Dio? _client;
  final DioClient? _dioClient;
  final AppCookieManager? _cookieManager;
  final Future<void> Function()? _reauthenticate;
  String? bxptUserId;

  late final SingleFlightSessionCoordinator _sessionCoordinator =
      SingleFlightSessionCoordinator(
    establishSession: ({required bool force}) =>
        _establishRepairSession(skipReuse: force),
    onInvalidate: () => bxptUserId = null,
  );

  RepairRpcClient({
    Dio? dio,
    DioClient? dioClient,
    AppCookieManager? cookieManager,
    Future<void> Function()? reauthenticate,
  })  : _client = dio,
        _dioClient = dioClient,
        _cookieManager = cookieManager,
        _reauthenticate = reauthenticate;

  Dio get dio => _client ?? (_dioClient ?? DioClient()).dio;
  AppCookieManager get _cookies => _cookieManager ?? AppCookieManager();

  void invalidateSession() => _sessionCoordinator.reset();

  Future<void> ensureSession({bool force = false}) =>
      _sessionCoordinator.ensureSession(force: force);

  Future<dynamic> rpc(String path, dynamic params) {
    return _sessionCoordinator.runWithSessionRetry(
      () => rpcRaw(path, params),
      shouldRetryError: (e) => e is RepairException && e.isUnauthorized,
    );
  }

  Future<T> runWithSessionRetry<T>(Future<T> Function() action) {
    return _sessionCoordinator.runWithSessionRetry(
      action,
      shouldRetryError: (e) => e is RepairException && e.isUnauthorized,
    );
  }

  Future<void> _establishRepairSession({bool skipReuse = false}) async {
    if (!skipReuse) {
      try {
        final identity = await rpcRaw('/v2/login/isAuthenticated', null);
        if (identity is Map && identity['id'] != null) {
          bxptUserId = identity['id']?.toString();
          return;
        }
      } catch (_) {}
    }

    try {
      if (_client == null) {
        await _cookies.dioCookieJar.delete(Uri.parse(baseUrl), true);
      }
    } catch (_) {}

    await _exchangeCasTicket();

    try {
      final identity = await rpcRaw('/v2/login/isAuthenticated', null);
      if (identity is Map && identity['id'] != null) {
        bxptUserId = identity['id']?.toString();
        return;
      }
    } catch (_) {}

    final reauthenticate = _reauthenticate;
    if (reauthenticate != null) {
      try {
        await reauthenticate();
        try {
          if (_client == null) {
            await _cookies.dioCookieJar.delete(Uri.parse(baseUrl), true);
          }
        } catch (_) {}
        await _exchangeCasTicket();
        final refreshedIdentity =
            await rpcRaw('/v2/login/isAuthenticated', null);
        if (refreshedIdentity is Map && refreshedIdentity['id'] != null) {
          bxptUserId = refreshedIdentity['id']?.toString();
          return;
        }
      } catch (_) {}
    }

    throw const RepairException(
      '报修平台登录凭证交换失败，请返回个人中心重新登录后重试',
      code: 401,
    );
  }

  Future<void> _exchangeCasTicket() async {
    var current = Uri.parse(AppConstants.repairsSsoUrl);
    for (var i = 0; i < 8; i++) {
      final response = await dio.getUri(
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
      final location = response.headers.value(HttpHeaders.locationHeader);
      if (location == null || location.isEmpty) break;
      var next = current.resolve(location);
      if (next.host == Uri.parse(baseUrl).host && next.scheme == 'http') {
        next = next.replace(scheme: 'https');
      }
      if (next == current) break;
      current = next;
    }
  }

  static String computeStamp(dynamic payload, int timestamp) {
    final rawStamp = 'jsonrpc: ${jsonEncode(payload)}';
    final hash = md5.convert(utf8.encode(rawStamp)).toString();
    return hash + timestamp.toRadixString(16);
  }

  Future<dynamic> rpcRaw(
    String path,
    dynamic params, {
    bool batch = false,
  }) async {
    final payload = batch
        ? params
        : {'jsonrpc': '2.0', 'method': path, 'id': '1', 'params': params};
    final now = DateTime.now().millisecondsSinceEpoch;
    final stamp = computeStamp(payload, now);
    final response = await dio.post(
      '$baseUrl/relax/mobile/rpc',
      queryParameters: {'p': path, 't': now},
      data: payload,
      options: Options(
        contentType: Headers.jsonContentType,
        responseType: ResponseType.plain,
        receiveTimeout: const Duration(seconds: 25),
        headers: {
          'Origin': baseUrl,
          'Referer': '$baseUrl/relax/mobile/index.html',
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
        throw const RepairException('报修会话已过期，请重新登录', code: 401);
      }
      throw const RepairException('报修平台暂时不可用，请稍后重试');
    }
    if (body['error'] != null) {
      final err = body['error'];
      final errCode =
          err is Map && err['code'] is int ? err['code'] as int : null;
      final msg = err is Map
          ? (err['message'] ?? err['data'] ?? '')
          : err.toString();
      final code = errCode ?? (response.statusCode == 401 ? 401 : null);
      throw RepairException(
        msg.isNotEmpty ? '报修服务异常: $msg' : '报修平台暂时不可用，请稍后重试',
        code: code,
      );
    }
    return body['result'];
  }

  Future<RepairAttachment> uploadAttachmentRaw({
    required RepairFormSession session,
    required RepairField field,
    required File file,
  }) async {
    final fileName = file.path.split(Platform.pathSeparator).last;
    final instance = '${session.instanceId}-${field.name}';
    final formData = FormData.fromMap({
      'uploadFile': await MultipartFile.fromFile(
        file.path,
        filename: fileName,
      ),
      'fileName': 'uploadFile',
      'subsystem': 'eui',
      'instance': instance,
    });

    final tm = DateTime.now().millisecondsSinceEpoch;
    final url = '$baseUrl/relax/mobile/rpc?tm=$tm&method=/v2/file/upload';

    final response = await dio.post(
      url,
      data: formData,
      options: Options(
        headers: {
          'Origin': baseUrl,
          'Referer': '$baseUrl/relax/mobile/index.html',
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
        throw const RepairException('报修会话已过期，请重新登录', code: 401);
      }
      throw const RepairException('上传附件失败，服务器未返回有效数据');
    }
    if (resData['error'] != null) {
      final err = resData['error'];
      final errCode =
          err is Map && err['code'] is int ? err['code'] as int : null;
      final msg = err is Map
          ? (err['message'] ?? err['data'] ?? '')
          : err.toString();
      throw RepairException(
        msg.isNotEmpty ? '上传附件失败: $msg' : '上传附件失败，服务器未返回有效数据',
        code: errCode ?? (response.statusCode == 401 ? 401 : null),
      );
    }

    return RepairAttachment.fromJson(resData.cast<String, dynamic>());
  }
}
