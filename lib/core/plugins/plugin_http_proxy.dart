import 'package:dio/dio.dart';
import 'plugin_manifest.dart';
import 'plugin_security.dart';

/// Exception thrown when a plugin HTTP request violates host policy.
class PluginHttpDeniedException implements Exception {
  final String message;
  const PluginHttpDeniedException(this.message);

  @override
  String toString() => 'PluginHttpDeniedException: $message';
}

/// Isolated HTTP proxy for plugins.
///
/// Uses a dedicated bare [Dio] instance that never attaches campus CAS cookies,
/// session jars, or host authentication headers.
class PluginHttpProxy {
  static const int maxTimeoutMs = 30000;
  static const int defaultTimeoutMs = 10000;
  static const Set<String> _allowedMethods = {
    'GET',
    'POST',
    'PUT',
    'PATCH',
    'DELETE',
    'HEAD',
  };

  final Dio _dio;

  PluginHttpProxy({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                responseType: ResponseType.plain,
                validateStatus: (_) => true,
              ),
            );

  Future<Map<String, dynamic>> execute({
    required PluginManifest manifest,
    required Map<String, dynamic> request,
  }) async {
    if (!manifest.hasPermission(PluginPermission.http)) {
      throw const PluginHttpDeniedException(
        'Plugin did not declare the "http" permission',
      );
    }

    final rawUrl = request['url'];
    if (rawUrl is! String || rawUrl.trim().isEmpty) {
      throw const PluginHttpDeniedException('Request url is required');
    }
    final uri = Uri.tryParse(rawUrl.trim());
    if (uri == null || !PluginSecurity.isDomainAllowed(uri, manifest.allowedDomains)) {
      throw PluginHttpDeniedException(
        'Domain is not allowed by manifest: $rawUrl',
      );
    }

    final method = ((request['method'] as String?) ?? 'GET').trim().toUpperCase();
    if (!_allowedMethods.contains(method)) {
      throw PluginHttpDeniedException('Unsupported HTTP method: $method');
    }

    final rawTimeout = request['timeoutMs'];
    final timeoutMs = rawTimeout is int
        ? rawTimeout.clamp(1000, maxTimeoutMs)
        : defaultTimeoutMs;

    final headers = <String, dynamic>{};
    final rawHeaders = request['headers'];
    if (rawHeaders is Map) {
      rawHeaders.forEach((key, value) {
        if (key is String && value != null) {
          headers[key] = value.toString();
        }
      });
    }

    final response = await _dio.request<String>(
      uri.toString(),
      data: request['body'],
      options: Options(
        method: method,
        headers: headers,
        responseType: ResponseType.plain,
        sendTimeout: Duration(milliseconds: timeoutMs),
        receiveTimeout: Duration(milliseconds: timeoutMs),
        validateStatus: (_) => true,
      ),
    );

    final responseHeaders = <String, String>{};
    response.headers.forEach((name, values) {
      if (values.isNotEmpty) {
        responseHeaders[name] = values.join(', ');
      }
    });

    return {
      'status': response.statusCode ?? 0,
      'headers': responseHeaders,
      'body': response.data ?? '',
    };
  }
}
