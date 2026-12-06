import 'dart:convert';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_logger.dart';

const String kDefaultServerBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://api.chilleast.soilzhu.su',
);

final serverApiClientProvider = Provider<ServerApiClient>((ref) {
  return ServerApiClient(baseUrl: kDefaultServerBaseUrl);
});

/// HTTP client for `chilleast-server` using stateless `X-Client-Session`
/// headers and the unified `{ ok, data, error }` response envelope.
class ServerApiClient {
  ServerApiClient({
    String baseUrl = kDefaultServerBaseUrl,
    Dio? dio,
  })  : _baseUrl = _normalizeBaseUrl(baseUrl),
        _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: _normalizeBaseUrl(baseUrl),
                connectTimeout: const Duration(seconds: 20),
                sendTimeout: const Duration(seconds: 30),
                receiveTimeout: const Duration(seconds: 45),
                headers: const <String, dynamic>{
                  'Content-Type': 'application/json',
                },
                validateStatus: (_) => true,
              ),
            );

  static const String _sessionStorageKey = 'chilleast_server_session_token';

  final String _baseUrl;
  final Dio _dio;
  final _logger = AppLogger.instance;
  String? _cachedSession;

  String get baseUrl => _baseUrl;
  Dio get dio => _dio;

  static String _normalizeBaseUrl(String url) {
    var trimmed = url.trim();
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed;
  }

  Future<String?> getSessionToken() async {
    if (_cachedSession != null && _cachedSession!.isNotEmpty) {
      return _cachedSession;
    }
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_sessionStorageKey);
    if (stored != null && stored.isNotEmpty) {
      _cachedSession = stored;
    }
    return _cachedSession;
  }

  Future<void> setSessionToken(String? token) async {
    final trimmed = token?.trim();
    _cachedSession = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
    final prefs = await SharedPreferences.getInstance();
    if (_cachedSession == null) {
      await prefs.remove(_sessionStorageKey);
    } else {
      await prefs.setString(_sessionStorageKey, _cachedSession!);
    }
  }

  Future<bool> hasSessionToken() async {
    final token = await getSessionToken();
    return token != null && token.isNotEmpty;
  }

  Future<T> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    return _request<T>('GET', path, queryParameters: queryParameters);
  }

  Future<List<int>?> getBytes(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final token = await getSessionToken();
    final headers = <String, dynamic>{
      if (token != null && token.isNotEmpty) 'X-Client-Session': token,
    };
    try {
      final response = await _dio.get<List<int>>(
        path,
        queryParameters: queryParameters,
        options: Options(
          headers: headers,
          responseType: ResponseType.bytes,
        ),
      );
      if (response.statusCode == 200) {
        return response.data;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<T> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
  }) async {
    return _request<T>(
      'POST',
      path,
      data: data,
      queryParameters: queryParameters,
    );
  }

  Future<T> _request<T>(
    String method,
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
  }) async {
    final token = await getSessionToken();
    final headers = <String, dynamic>{
      if (token != null && token.isNotEmpty) 'X-Client-Session': token,
    };

    Response<dynamic> response;
    try {
      response = await _dio.request<dynamic>(
        path,
        data: data,
        queryParameters: queryParameters,
        options: Options(method: method, headers: headers),
      );
    } on DioException catch (e) {
      throw NetworkFailureException(
        '网络请求失败: ${e.message ?? e.type.name}',
        e.type.name,
        e,
      );
    }

    // Sync refreshed X-Client-Session header if returned by server.
    final nextSession = response.headers.value('x-client-session') ??
        response.headers.value('X-Client-Session');
    if (nextSession != null && nextSession.trim().isNotEmpty) {
      await setSessionToken(nextSession);
    }

    dynamic payload = response.data;
    if (payload is String && payload.trim().isNotEmpty) {
      try {
        payload = jsonDecode(payload);
      } catch (_) {}
    }

    if (payload is Map) {
      final map = Map<String, dynamic>.from(payload);
      if (map['ok'] == true) {
        return map['data'] as T;
      }
      if (map['ok'] == false) {
        final err = map['error'];
        final code = err is Map ? err['code']?.toString() : null;
        final msg = err is Map
            ? (err['message']?.toString() ?? '请求失败')
            : '请求失败';
        throw _mapServerError(response.statusCode ?? 500, code, msg);
      }
    }

    final status = response.statusCode ?? 0;
    if (status == 401) {
      throw const SessionExpiredException('会话已过期，请重新登录', 'session_expired');
    }
    if (status >= 400) {
      throw NetworkFailureException('服务器返回错误: HTTP $status', '$status');
    }
    return payload as T;
  }

  /// Proxies an external LLM API request through `chilleast-server`
  /// (`/api/ai/proxy`) to avoid browser CORS restrictions on Web.
  Future<Response<ResponseBody>> postAiProxyRaw({
    required String url,
    String method = 'POST',
    Map<String, String>? headers,
    dynamic body,
  }) async {
    final token = await getSessionToken();
    if (token == null || token.isEmpty) {
      throw const SessionExpiredException('请先登录校园账号后再使用 AI 助手');
    }
    try {
      return await _dio.post<ResponseBody>(
        '/api/ai/proxy',
        data: <String, dynamic>{
          'url': url,
          'method': method,
          if (headers != null) 'headers': headers,
          if (body != null) 'body': body,
        },
        options: Options(
          headers: <String, dynamic>{
            'X-Client-Session': token,
          },
          responseType: ResponseType.stream,
          validateStatus: (_) => true,
        ),
      );
    } on DioException catch (e) {
      _logger.e('AI proxy request failed: $e');
      throw NetworkFailureException(
        'AI 代理请求失败: ${e.message ?? e.type.name}',
        e.type.name,
        e,
      );
    }
  }

  CampusException _mapServerError(int status, String? code, String message) {
    switch (code) {
      case 'session_expired':
      case 'unauthorized':
        return SessionExpiredException(message, code);
      case 'invalid_credentials':
        return AuthException(message, code);
      case 'network_failure':
        return NetworkFailureException(message, code);
      case 'upstream_changed':
        return UpstreamChangedException(message, code);
      default:
        if (status == 401) {
          return SessionExpiredException(message, code ?? '401');
        }
        return CampusException(message, code: code);
    }
  }
}
