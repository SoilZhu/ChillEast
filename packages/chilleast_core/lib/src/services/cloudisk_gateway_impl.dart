import 'dart:convert';

import 'package:dio/dio.dart';

import '../contracts/campus_exception.dart';
import '../contracts/cloudisk_gateway.dart';
import '../contracts/host_ports.dart';
import '../models/cloudisk_models.dart';
import '../parsers/cloudisk_parser.dart';

/// Pure-Dart implementation of [CloudiskGateway] talking to `pan-yz.cldisk.com`.
class CloudiskGatewayImpl implements CloudiskGateway {
  CloudiskGatewayImpl({
    required Dio dio,
    CampusLogger? logger,
    String host = defaultHost,
    String schoolFid = defaultSchoolFid,
  })  : _dio = dio,
        _logger = logger,
        _host = host.endsWith('/') ? host.substring(0, host.length - 1) : host,
        _schoolFid = schoolFid;

  static const String defaultHost = 'https://pan-yz.cldisk.com';
  static const String defaultSchoolFid = '128516';
  static const String appId = '3F6410F7-344C-48C3-BC43-168936D1074B';

  final Dio _dio;
  final CampusLogger? _logger;
  final String _host;
  final String _schoolFid;
  CloudiskSession? _session;

  String get _uploadPageUrl =>
      '$_host/pcuserpan/upload?bigFile=0&yunpanFidEnc=&barrierFree=false&isSuperstarfirefly=';

  @override
  void invalidateSession() => _session = null;

  static bool _isPassportLogin(Uri uri) =>
      uri.host.contains('passport') ||
      (uri.host == 'sso.hunau.edu.cn' && uri.path.contains('login'));

  @override
  Future<CloudiskSession> ensureSession({bool forceRefresh = false}) async {
    if (!forceRefresh && _session != null) return _session!;
    _session = null;
    var uri = Uri.parse('$_host/');
    String? html;
    for (var i = 0; i < 10; i++) {
      final resp = await _dio.get<String>(
        uri.toString(),
        options: Options(
          responseType: ResponseType.plain,
          followRedirects: false,
          validateStatus: (_) => true,
          headers: {'Referer': '$_host/'},
        ),
      );
      final status = resp.statusCode ?? 0;
      if ([301, 302, 303, 307, 308].contains(status)) {
        final loc = resp.headers.value('location');
        if (loc == null || loc.isEmpty) {
          throw const CampusException('云盘登录跳转异常');
        }
        uri = uri.resolve(loc);
        if (_isPassportLogin(uri)) {
          throw const SessionExpiredException('超星登录已过期，请重新登录');
        }
        continue;
      }
      if (status == 401 || status == 403) {
        throw const SessionExpiredException('超星登录已过期，请重新登录');
      }
      if (status < 200 || status >= 400) {
        throw NetworkFailureException('云盘首页异常 HTTP $status');
      }
      if (_isPassportLogin(uri)) {
        throw const SessionExpiredException('超星登录已过期，请重新登录');
      }
      html = resp.data ?? '';
      break;
    }
    if (html == null) {
      throw const CampusException('云盘登录跳转次数过多');
    }
    _session = CloudiskParser.parseSession(html);
    _logger?.call(
      CampusLogLevel.info,
      'Cloudisk session ready, puid=${_session!.puid}',
    );
    return _session!;
  }

  Future<T> _withSessionRetry<T>(
    Future<T> Function(CloudiskSession s) run,
  ) async {
    try {
      return await run(await ensureSession());
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 || e.response?.statusCode == 403) {
        invalidateSession();
        return await run(await ensureSession(forceRefresh: true));
      }
      rethrow;
    }
  }

  static void _throwIfHttpAuth(Response<dynamic> resp) {
    final code = resp.statusCode ?? 0;
    if (code == 401 || code == 403) {
      throw const SessionExpiredException('超星登录已过期，请重新登录');
    }
  }

  static dynamic _asJson(dynamic data) {
    if (data is Map) return data;
    if (data is String && data.isNotEmpty) {
      try {
        return jsonDecode(data);
      } catch (_) {}
      final lower = data.toLowerCase();
      if (lower.contains('passport') &&
          (lower.contains('login') || lower.contains('登录'))) {
        throw const SessionExpiredException('超星登录已过期，请重新登录');
      }
    }
    throw const UpstreamChangedException('云盘返回数据格式异常');
  }

  @override
  Future<CloudiskListResult> listRes({
    required String parentId,
    int page = 1,
    int size = 60,
  }) {
    return _withSessionRetry((s) async {
      final resp = await _dio.get<dynamic>(
        '$_host/opt/listres',
        queryParameters: {
          'puid': s.puid,
          'shareid': 0,
          'parentId': parentId,
          'page': page,
          'size': size,
          'enc': s.enc,
          'filterType': '',
          'orderField': 'default',
          'orderType': 'desc',
        },
        options: Options(
          headers: {
            'Referer': '$_host/?_puid=${s.puid}',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );
      _throwIfHttpAuth(resp);
      final body = _asJson(resp.data);
      if (body is! Map) {
        throw const UpstreamChangedException('目录列表格式异常');
      }
      final list = body['list'];
      if (list is! List) {
        throw const UpstreamChangedException('目录列表格式异常');
      }
      final total = body['totalCount'];
      return CloudiskListResult(
        totalCount: total is int ? total : list.length,
        entries: list
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList(),
      );
    });
  }

  @override
  Future<Map<String, dynamic>> uploadJson({
    required String folderId,
    required String filename,
    required List<int> bytes,
  }) {
    return _withSessionRetry((s) async {
      final genResp = await _dio.get<dynamic>(
        '$_host/pcuserpanUpload/generateUploadUrl',
        queryParameters: {
          'puid': s.puid,
          'folderUpload': false,
          'fldid': folderId,
          '_token': s.token,
          'fid': _schoolFid,
        },
        options: Options(
          headers: {
            'Referer': _uploadPageUrl,
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );
      _throwIfHttpAuth(genResp);
      final gen = _asJson(genResp.data);
      final uploadUrl = gen is Map ? gen['uploadUrl'] as String? : null;
      if (uploadUrl == null || uploadUrl.isEmpty) {
        throw const CampusException('获取上传地址失败');
      }
      final url =
          uploadUrl.startsWith('http') ? uploadUrl : '$_host$uploadUrl';

      final form = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: filename),
      });
      final upResp = await _dio.post<dynamic>(
        url,
        data: form,
        options: Options(
          headers: {
            'Origin': _host,
            'Referer': _uploadPageUrl,
          },
        ),
      );
      _throwIfHttpAuth(upResp);
      final up = _asJson(upResp.data);
      if (up is! Map || up['result'] != true || up['data'] is! Map) {
        throw CampusException('上传失败：${up is Map ? up['msg'] : up}');
      }
      final data = Map<String, dynamic>.from(up['data'] as Map);
      final size = int.tryParse('${data['size']}');
      if (data['resid'] == null || size != bytes.length) {
        throw const CampusException('上传校验失败（回执大小不一致）');
      }
      return data;
    });
  }

  @override
  Future<void> deleteRes({
    required String resid,
    required String encryptedId,
    required String puid,
  }) {
    return _withSessionRetry((s) async {
      final resp = await _dio.post<dynamic>(
        '$_host/opt/delres',
        data: {
          'resids': resid,
          'resourcetype': 0,
          'puids': puid,
          'encryptedids': encryptedId,
        },
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          headers: {
            'Origin': _host,
            'Referer': '$_host/?_puid=${s.puid}',
            'X-Requested-With': 'XMLHttpRequest',
          },
        ),
      );
      _throwIfHttpAuth(resp);
      final body = _asJson(resp.data);
      if (body is! Map || body['success'] != true) {
        throw CampusException('删除失败：${body is Map ? body['msg'] : body}');
      }
    });
  }

  @override
  Future<List<int>> downloadBytes({
    required String resid,
    required String encryptedId,
    required String puid,
    required String folderId,
  }) {
    return _withSessionRetry((s) async {
      final resp = await _dio.get<dynamic>(
        '$_host/download/downloadFileV2',
        queryParameters: {
          'fleid': resid,
          'puid': puid,
          'currentFolderId': folderId,
          'p_auth_token': '',
          'encryptedId': encryptedId,
          'auditRecordIdEnc': '',
        },
        options: Options(
          responseType: ResponseType.plain,
          followRedirects: false,
          validateStatus: (_) => true,
          headers: {'Referer': '$_host/?_puid=${s.puid}'},
        ),
      );
      _throwIfHttpAuth(resp);
      final loc = resp.headers.value('location');
      if ((resp.statusCode ?? 0) != 302 || loc == null || loc.isEmpty) {
        throw const CampusException('获取下载地址失败');
      }
      final url = Uri.parse('$_host/').resolve(loc).toString();
      final fileResp = await _dio.get<List<int>>(
        url,
        options: Options(
          responseType: ResponseType.bytes,
          followRedirects: true,
          validateStatus: (_) => true,
          headers: {'Referer': '$_host/?_puid=${s.puid}'},
        ),
      );
      _throwIfHttpAuth(fileResp);
      final bytes = fileResp.data;
      if ((fileResp.statusCode ?? 0) != 200 || bytes == null) {
        throw NetworkFailureException('下载失败 HTTP ${fileResp.statusCode}');
      }
      return bytes;
    });
  }
}
