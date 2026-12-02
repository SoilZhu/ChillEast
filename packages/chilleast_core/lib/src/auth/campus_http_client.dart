import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../contracts/campus_exception.dart';
import '../contracts/host_ports.dart';
import 'campus_cookie_jar.dart';
import 'campus_endpoints.dart';

/// Optional per-hop URI guard; returning `false` aborts the request.
typedef CampusHostGuard = bool Function(Uri uri);

/// Response returned by [CampusHttpClient].
class CampusHttpResponse {
  const CampusHttpResponse({
    required this.statusCode,
    required this.finalUri,
    required this.headers,
    required this.body,
    required this.rawBytes,
    required this.hops,
  });

  final int statusCode;
  final Uri finalUri;
  final Map<String, List<String>> headers;
  final String body;
  final Uint8List rawBytes;
  final List<Uri> hops;

  /// Case-insensitive lookup for the first value of [name].
  String? headerValue(String name) {
    final lower = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == lower && entry.value.isNotEmpty) {
        return entry.value.first;
      }
    }
    return null;
  }

  /// Case-insensitive lookup for all values of [name].
  List<String> headerValues(String name) {
    final lower = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == lower) {
        return entry.value;
      }
    }
    return const [];
  }
}

/// Pure-Dart HTTP session client built on [Dio] and [CampusCookieJar].
///
/// Follows 3xx redirects manually hop-by-hop so intermediate `Set-Cookie`
/// headers (e.g. CAS `ticket` -> `JSESSIONID`) are absorbed strictly against
/// each hop's origin without leaking host-only cookies across redirect targets.
class CampusHttpClient {
  CampusHttpClient({
    Dio? dio,
    CampusCookieJar? cookieJar,
    CampusLogger? logger,
    this.defaultUserAgent = CampusEndpoints.defaultMobileUserAgent,
    this.defaultUpgradeInsecureHosts =
        CampusEndpoints.defaultUpgradeInsecureHosts,
  })  : _dio = dio ?? _createDefaultDio(),
        cookieJar = cookieJar ?? CampusCookieJar(),
        _logger = logger;

  final Dio _dio;
  final CampusCookieJar cookieJar;
  final CampusLogger? _logger;
  final String defaultUserAgent;
  final List<String> defaultUpgradeInsecureHosts;

  /// Exposes the underlying [Dio] instance for callers needing raw Dio access.
  Dio get dio => _dio;

  static Dio _createDefaultDio() {
    return Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 15),
        sendTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        followRedirects: false,
        validateStatus: (_) => true,
        responseType: ResponseType.bytes,
      ),
    );
  }

  static bool isRedirectStatus(int status) =>
      status == 301 ||
      status == 302 ||
      status == 303 ||
      status == 307 ||
      status == 308;

  Future<CampusHttpResponse> get(
    Uri uri, {
    Map<String, String>? headers,
    Uri? referer,
    bool followRedirects = true,
    int maxRedirects = 10,
    CampusHostGuard? guard,
    List<String>? upgradeInsecureHosts,
    Duration? timeout,
    void Function(Uri upgraded)? onInsecureUpgrade,
    CancelToken? cancelToken,
  }) {
    return request(
      'GET',
      uri,
      headers: headers,
      referer: referer,
      followRedirects: followRedirects,
      maxRedirects: maxRedirects,
      guard: guard,
      upgradeInsecureHosts: upgradeInsecureHosts,
      onInsecureUpgrade: onInsecureUpgrade,
      timeout: timeout,
      cancelToken: cancelToken,
    );
  }

  Future<CampusHttpResponse> postForm(
    Uri uri,
    Object fields, {
    Map<String, String>? headers,
    Uri? referer,
    bool followRedirects = true,
    int maxRedirects = 10,
    CampusHostGuard? guard,
    List<String>? upgradeInsecureHosts,
    void Function(Uri upgraded)? onInsecureUpgrade,
    void Function(String method, Uri uri)? onHopStart,
    void Function(String method, Uri uri, int statusCode)? onHopComplete,
    Duration? timeout,
    CancelToken? cancelToken,
  }) {
    final Iterable<MapEntry<String, String>> entries;
    if (fields is Map<String, String>) {
      entries = fields.entries;
    } else if (fields is Map) {
      entries = fields.entries
          .map((e) => MapEntry(e.key.toString(), e.value.toString()));
    } else if (fields is Iterable<MapEntry<String, String>>) {
      entries = fields;
    } else {
      throw ArgumentError.value(
        fields,
        'fields',
        'Expected Map or Iterable<MapEntry<String, String>>',
      );
    }

    return request(
      'POST',
      uri,
      body: encodeForm(entries),
      contentType: Headers.formUrlEncodedContentType,
      headers: headers,
      referer: referer,
      followRedirects: followRedirects,
      maxRedirects: maxRedirects,
      guard: guard,
      upgradeInsecureHosts: upgradeInsecureHosts,
      onInsecureUpgrade: onInsecureUpgrade,
      onHopStart: onHopStart,
      onHopComplete: onHopComplete,
      timeout: timeout,
      cancelToken: cancelToken,
    );
  }

  Future<CampusHttpResponse> postJson(
    Uri uri,
    Object? payload, {
    Map<String, String>? headers,
    Uri? referer,
    bool followRedirects = true,
    int maxRedirects = 10,
    CampusHostGuard? guard,
    List<String>? upgradeInsecureHosts,
    Duration? timeout,
    CancelToken? cancelToken,
  }) {
    return request(
      'POST',
      uri,
      body: jsonEncode(payload),
      contentType: Headers.jsonContentType,
      headers: headers,
      referer: referer,
      followRedirects: followRedirects,
      maxRedirects: maxRedirects,
      guard: guard,
      upgradeInsecureHosts: upgradeInsecureHosts,
      timeout: timeout,
      cancelToken: cancelToken,
    );
  }

  Future<CampusHttpResponse> postMultipart(
    Uri uri,
    FormData formData, {
    Map<String, String>? headers,
    Uri? referer,
    bool followRedirects = true,
    int maxRedirects = 10,
    CampusHostGuard? guard,
    List<String>? upgradeInsecureHosts,
    Duration? timeout,
    CancelToken? cancelToken,
  }) {
    return request(
      'POST',
      uri,
      body: formData,
      headers: headers,
      referer: referer,
      followRedirects: followRedirects,
      maxRedirects: maxRedirects,
      guard: guard,
      upgradeInsecureHosts: upgradeInsecureHosts,
      timeout: timeout,
      cancelToken: cancelToken,
    );
  }

  Future<CampusHttpResponse> request(
    String method,
    Uri uri, {
    Object? body,
    String? contentType,
    Map<String, String>? headers,
    Uri? referer,
    bool followRedirects = true,
    int maxRedirects = 10,
    CampusHostGuard? guard,
    List<String>? upgradeInsecureHosts,
    void Function(Uri upgraded)? onInsecureUpgrade,
    void Function(String method, Uri uri)? onHopStart,
    void Function(String method, Uri uri, int statusCode)? onHopComplete,
    Duration? timeout,
    CancelToken? cancelToken,
  }) async {
    var currentMethod = method.toUpperCase();
    var currentBody = body;
    var currentContentType = contentType;
    var currentHeaders =
        headers != null ? Map<String, String>.from(headers) : null;
    var currentUri = uri;
    var currentReferer = referer;
    final upgradeHosts = upgradeInsecureHosts ?? defaultUpgradeInsecureHosts;
    final hops = <Uri>[];

    for (var hop = 0; hop < maxRedirects; hop++) {
      if (currentUri.scheme == 'http' &&
          (!currentUri.hasPort || currentUri.port == 80) &&
          currentUri.userInfo.isEmpty &&
          upgradeHosts.contains(currentUri.host)) {
        _logger?.call(
          CampusLogLevel.debug,
          'Upgrading insecure redirect target to HTTPS: ${currentUri.host}',
        );
        currentUri = currentUri.replace(scheme: 'https', port: 443);
        onInsecureUpgrade?.call(currentUri);
      }

      if (guard != null && !guard(currentUri)) {
        throw AuthException(
          '请求被安全策略拦截：${currentUri.scheme}://${currentUri.host}',
          'untrusted_redirect',
        );
      }

      hops.add(currentUri);

      final reqHeaders = <String, dynamic>{
        if (currentHeaders != null) ...currentHeaders,
      };
      if (!_hasHeader(reqHeaders, 'User-Agent')) {
        reqHeaders['User-Agent'] = defaultUserAgent;
      }
      if (!_hasHeader(reqHeaders, 'Accept-Language')) {
        reqHeaders['Accept-Language'] = 'zh-CN,zh;q=0.9,en;q=0.8';
      }
      if (currentReferer != null && !_hasHeader(reqHeaders, 'Referer')) {
        reqHeaders['Referer'] = currentReferer.toString();
      }
      final cookieHeader = cookieJar.cookieHeaderFor(currentUri);
      if (cookieHeader != null && !_hasHeader(reqHeaders, 'Cookie')) {
        reqHeaders['Cookie'] = cookieHeader;
      }

      final Response<List<int>> response;
      onHopStart?.call(currentMethod, currentUri);
      try {
        response = await _dio.requestUri<List<int>>(
          currentUri,
          data: currentBody,
          cancelToken: cancelToken,
          options: Options(
            method: currentMethod,
            contentType: currentContentType,
            headers: reqHeaders,
            followRedirects: false,
            validateStatus: (_) => true,
            responseType: ResponseType.bytes,
            receiveTimeout: timeout,
            sendTimeout: timeout,
          ),
        );
      } on DioException catch (error) {
        throw _mapDioException(error, currentUri);
      }

      final setCookies = response.headers[HttpHeaders.setCookieHeader] ?? const [];
      cookieJar.absorbFromResponse(currentUri, setCookies);

      final status = response.statusCode ?? 0;
      onHopComplete?.call(currentMethod, currentUri, status);
      final rawBytes = Uint8List.fromList(response.data ?? const <int>[]);
      final responseHeaders = response.headers.map;

      if (!followRedirects || !isRedirectStatus(status)) {
        final contentTypeHeader = _firstHeader(responseHeaders, 'content-type');
        return CampusHttpResponse(
          statusCode: status,
          finalUri: currentUri,
          headers: responseHeaders,
          body: decodeBody(rawBytes, contentTypeHeader),
          rawBytes: rawBytes,
          hops: hops,
        );
      }

      final location = _firstHeader(responseHeaders, HttpHeaders.locationHeader);
      if (location == null || location.isEmpty) {
        return CampusHttpResponse(
          statusCode: status,
          finalUri: currentUri,
          headers: responseHeaders,
          body: '',
          rawBytes: rawBytes,
          hops: hops,
        );
      }

      if ((status == 307 || status == 308) &&
          currentMethod != 'GET' &&
          currentMethod != 'HEAD') {
        throw AuthException(
          '重定向要求重复提交请求体，已停止以避免重复认证',
          'redirect_resubmit_blocked',
        );
      }

      if (status == 301 || status == 302 || status == 303) {
        currentMethod = 'GET';
        currentBody = null;
        currentContentType = null;
        currentHeaders?.removeWhere(
          (k, _) => k.toLowerCase() == 'origin',
        );
      }

      final nextUri = currentUri.resolve(location);
      if (currentReferer != null && nextUri.origin != currentReferer.origin) {
        currentReferer = Uri.parse('${currentReferer.origin}/');
      }
      currentUri = nextUri;
    }

    throw NetworkFailureException(
      '重定向次数超出限制（$maxRedirects）',
      'too_many_redirects',
    );
  }

  /// Closes the underlying [Dio] client.
  void close({bool force = false}) {
    _dio.close(force: force);
  }

  static String encodeForm(Iterable<MapEntry<String, String>> fields) => fields
      .map(
        (e) =>
            '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}',
      )
      .join('&');

  /// Decodes raw response bytes using the charset declared in [contentType]
  /// or HTML `<meta charset=...>`, falling back to UTF-8.
  static String decodeBody(Uint8List bytes, String? contentType) {
    if (bytes.isEmpty) return '';
    final charset = _sniffCharset(bytes, contentType);
    if (charset == 'iso-8859-1' || charset == 'latin1') {
      return latin1.decode(bytes);
    }
    return utf8.decode(bytes, allowMalformed: true);
  }

  static String _sniffCharset(Uint8List bytes, String? contentType) {
    final fromHeader = RegExp(r'charset=["\x27]?([\w-]+)', caseSensitive: false)
        .firstMatch(contentType ?? '')
        ?.group(1);
    if (fromHeader != null) return fromHeader.toLowerCase();

    final headLen = bytes.length < 2048 ? bytes.length : 2048;
    final head = latin1.decode(bytes.sublist(0, headLen));
    final fromMeta =
        RegExp(r'<meta[^>]+charset=["\x27]?([\w-]+)', caseSensitive: false)
                .firstMatch(head)
                ?.group(1) ??
            RegExp(r'<\?xml[^>]+encoding=["\x27]([\w-]+)', caseSensitive: false)
                .firstMatch(head)
                ?.group(1);
    return (fromMeta ?? 'utf-8').toLowerCase();
  }

  static bool _hasHeader(Map<String, dynamic> headers, String target) {
    final lower = target.toLowerCase();
    return headers.keys.any((k) => k.toLowerCase() == lower);
  }

  static String? _firstHeader(Map<String, List<String>> headers, String name) {
    final lower = name.toLowerCase();
    for (final entry in headers.entries) {
      if (entry.key.toLowerCase() == lower && entry.value.isNotEmpty) {
        return entry.value.first;
      }
    }
    return null;
  }

  static NetworkFailureException _mapDioException(
    DioException error,
    Uri uri,
  ) {
    final cause = error.error;
    String code;
    String reason;

    if (error.type == DioExceptionType.badCertificate || cause is TlsException) {
      final isCert = error.type == DioExceptionType.badCertificate ||
          cause.toString().contains('CERTIFICATE_VERIFY_FAILED');
      code = isCert ? 'tls_certificate' : 'tls_handshake';
      reason = isCert
          ? 'TLS 证书校验失败，请检查设备时间和网络代理'
          : 'TLS 握手失败，请检查网络代理或网络拦截';
    } else if (cause is SocketException &&
        error.type != DioExceptionType.connectionTimeout) {
      final msg = cause.message.toLowerCase();
      if (msg.contains('failed host lookup') ||
          msg.contains('name or service not known') ||
          msg.contains('temporary failure in name resolution') ||
          msg.contains('nodename nor servname')) {
        code = 'dns_lookup';
        reason = 'DNS 域名解析失败，请检查 DNS 或网络连接';
      } else if (msg.contains('connection refused')) {
        code = 'connection_refused';
        reason = '服务器或代理拒绝连接';
      } else if (msg.contains('connection reset') ||
          msg.contains('connection abort')) {
        code = 'connection_reset';
        reason = '连接被服务器或中间网络重置';
      } else if (msg.contains('network is unreachable') ||
          msg.contains('no route to host')) {
        code = 'network_unreachable';
        reason = '没有可用的网络路由';
      } else {
        code = 'socket_error';
        reason = '网络连接异常';
      }
    } else if (cause is HttpException) {
      code = 'http_connection';
      reason = 'HTTP 连接异常';
    } else {
      code = error.type.name;
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
          final seconds = error.requestOptions.connectTimeout?.inSeconds;
          reason = '建立连接超时${seconds == null ? '' : '（$seconds 秒）'}';
        case DioExceptionType.sendTimeout:
          reason = '发送请求超时';
        case DioExceptionType.receiveTimeout:
          final seconds = error.requestOptions.receiveTimeout?.inSeconds;
          reason = '等待服务器响应超时${seconds == null ? '' : '（$seconds 秒）'}';
        case DioExceptionType.badResponse:
          final status = error.response?.statusCode;
          reason = '服务器返回异常 HTTP 状态${status == null ? '' : ' $status'}';
        case DioExceptionType.cancel:
          reason = '请求已取消';
        case DioExceptionType.connectionError:
          reason = '无法建立网络连接';
        case DioExceptionType.badCertificate:
          reason = 'TLS 证书校验失败';
        case DioExceptionType.unknown:
        default:
          reason = '网络客户端发生未分类异常';
      }
    }

    return NetworkFailureException(
      '$reason（${uri.host}）',
      'network_$code',
      error,
    );
  }
}
