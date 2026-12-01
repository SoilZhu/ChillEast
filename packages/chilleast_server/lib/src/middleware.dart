import 'dart:convert';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:shelf/shelf.dart';

/// Standard CORS headers allowing any custom frontend origin to call the local server.
const Map<String, String> defaultCorsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
  'Access-Control-Allow-Headers':
      'Origin, Content-Type, Accept, Authorization, X-Requested-With, X-Client-Session, X-Local-Token',
  'Access-Control-Expose-Headers': 'X-Client-Session',
  'Access-Control-Max-Age': '86400',
};

/// JSON content-type header applied to API responses.
const Map<String, String> jsonContentTypeHeaders = {
  'Content-Type': 'application/json; charset=utf-8',
};

/// Exception thrown when an incoming HTTP request fails validation.
class BadRequestException implements Exception {
  const BadRequestException(this.message, {this.code = 'bad_request'});

  final String message;
  final String code;

  @override
  String toString() => 'BadRequestException($code): $message';
}

/// Exception thrown when a requested resource cannot be located.
class NotFoundException implements Exception {
  const NotFoundException(this.message, {this.code = 'not_found'});

  final String message;
  final String code;

  @override
  String toString() => 'NotFoundException($code): $message';
}

/// Exception thrown when a request lacks valid authentication or local token.
class UnauthorizedException implements Exception {
  const UnauthorizedException(this.message, {this.code = 'unauthorized'});

  final String message;
  final String code;

  @override
  String toString() => 'UnauthorizedException($code): $message';
}

/// Exception thrown when an HTTP method is not supported on a route.
class MethodNotAllowedException implements Exception {
  const MethodNotAllowedException(
    this.message, {
    this.code = 'method_not_allowed',
  });

  final String message;
  final String code;

  @override
  String toString() => 'MethodNotAllowedException($code): $message';
}

/// Exception thrown when a request payload exceeds the allowed size limit.
class PayloadTooLargeException implements Exception {
  const PayloadTooLargeException(
    this.message, {
    this.code = 'payload_too_large',
  });

  final String message;
  final String code;

  @override
  String toString() => 'PayloadTooLargeException($code): $message';
}

/// Builds a standardized JSON success response `{"ok": true, "data": ...}`.
Response jsonOkResponse(
  Object? data, {
  int statusCode = 200,
  Map<String, Object?>? extra,
}) {
  return Response(
    statusCode,
    body: jsonEncode(<String, Object?>{
      'ok': true,
      'data': data,
      if (extra != null) ...extra,
    }),
    headers: jsonContentTypeHeaders,
  );
}

/// Builds a standardized JSON error response
/// `{"ok": false, "error": {"code": ..., "message": ...}}`.
Response jsonErrorResponse({
  required int statusCode,
  required String code,
  required String message,
  Map<String, Object?>? extra,
}) {
  return Response(
    statusCode,
    body: jsonEncode(<String, Object?>{
      'ok': false,
      'error': <String, Object?>{
        'code': code,
        'message': message,
        if (extra != null) ...extra,
      },
    }),
    headers: jsonContentTypeHeaders,
  );
}

/// Maps [error] to an HTTP status code and machine-readable error payload.
({int statusCode, String code, String message}) mapErrorToHttp(Object error) {
  if (error is BadRequestException) {
    return (statusCode: 400, code: error.code, message: error.message);
  }
  if (error is UnauthorizedException) {
    return (statusCode: 401, code: error.code, message: error.message);
  }
  if (error is NotFoundException) {
    return (statusCode: 404, code: error.code, message: error.message);
  }
  if (error is MethodNotAllowedException) {
    return (statusCode: 405, code: error.code, message: error.message);
  }
  if (error is PayloadTooLargeException) {
    return (statusCode: 413, code: error.code, message: error.message);
  }
  if (error is AuthException) {
    return (
      statusCode: 401,
      code: error.code ?? 'auth_failed',
      message: error.message,
    );
  }
  if (error is SessionExpiredException) {
    return (
      statusCode: 401,
      code: error.code ?? 'session_expired',
      message: error.message,
    );
  }
  if (error is AuthorizationException) {
    return (
      statusCode: 403,
      code: error.code ?? 'forbidden',
      message: error.message,
    );
  }
  if (error is UpstreamChangedException) {
    return (
      statusCode: 502,
      code: error.code ?? 'upstream_changed',
      message: error.message,
    );
  }
  if (error is NetworkFailureException) {
    return (
      statusCode: 502,
      code: error.code ?? 'network_failure',
      message: error.message,
    );
  }
  if (error is CampusException) {
    return (
      statusCode: 400,
      code: error.code ?? 'campus_error',
      message: error.message,
    );
  }
  if (error is FormatException) {
    return (statusCode: 400, code: 'bad_request', message: error.message);
  }
  if (error is ArgumentError) {
    return (
      statusCode: 400,
      code: 'bad_request',
      message: error.message?.toString() ?? error.toString(),
    );
  }
  return (
    statusCode: 500,
    code: 'internal_error',
    message: error.toString(),
  );
}

/// Returns `true` if [host] is a loopback interface (`127.0.0.1`, `localhost`,
/// `::1`, or `[::1]`).
bool isLoopbackHost(String host) {
  final normalized = host.trim().toLowerCase();
  return normalized == '127.0.0.1' ||
      normalized == 'localhost' ||
      normalized == '::1' ||
      normalized == '[::1]';
}

/// Returns `true` if [origin] is a loopback HTTP/HTTPS origin
/// (`http://localhost:*`, `http://127.0.0.1:*`, `http://[::1]:*`).
bool isAllowedLocalOrigin(String origin) {
  final uri = Uri.tryParse(origin.trim());
  if (uri == null) {
    return false;
  }
  if (uri.scheme != 'http' && uri.scheme != 'https') {
    return false;
  }
  return isLoopbackHost(uri.host);
}

bool _constantTimeEquals(String a, String b) {
  if (a.length != b.length) {
    return false;
  }
  var diff = 0;
  for (var i = 0; i < a.length; i++) {
    diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
  }
  return diff == 0;
}

/// Middleware adding CORS headers and answering `OPTIONS` preflight requests.
///
/// When [restrictToLocalhost] is `true`, `Access-Control-Allow-Origin` is
/// echoed only for loopback origins (or `allowedOrigins`), and non-loopback
/// browser origins receive `403 Forbidden`.
Middleware corsMiddleware({
  Map<String, String> headers = defaultCorsHeaders,
  bool restrictToLocalhost = false,
  Set<String>? allowedOrigins,
}) {
  return (Handler innerHandler) {
    return (Request request) async {
      Map<String, String> resolvedHeaders = headers;

      if (restrictToLocalhost || allowedOrigins != null) {
        final origin = request.headers['origin'];
        if (origin != null && origin.isNotEmpty) {
          final allowed = (allowedOrigins != null &&
                  allowedOrigins.contains(origin)) ||
              (restrictToLocalhost && isAllowedLocalOrigin(origin));
          if (!allowed) {
            return jsonErrorResponse(
              statusCode: 403,
              code: 'origin_forbidden',
              message: 'Origin "$origin" is not allowed by local CORS policy',
            );
          }
          resolvedHeaders = <String, String>{
            ...headers,
            'Access-Control-Allow-Origin': origin,
            'Vary': 'Origin',
          };
        } else {
          resolvedHeaders = <String, String>{
            ...headers,
            'Access-Control-Allow-Origin': 'http://127.0.0.1',
          };
        }
      }

      if (request.method.toUpperCase() == 'OPTIONS') {
        return Response.ok('', headers: resolvedHeaders);
      }

      final response = await innerHandler(request);
      return response.change(headers: resolvedHeaders);
    };
  };
}

/// Middleware enforcing a local IPC guard token when [expectedToken] is
/// non-empty.
///
/// Clients may pass the token via `X-Local-Token: <token>` or
/// `Authorization: Bearer <token>`. Paths in [exemptPaths] (such as `/health`)
/// and `OPTIONS` preflight requests bypass the check.
Middleware localTokenGuardMiddleware({
  String? expectedToken,
  Set<String> exemptPaths = const {'/health', '/api/health', '/api', '/api/'},
}) {
  final token = expectedToken?.trim();
  if (token == null || token.isEmpty) {
    return (Handler innerHandler) => innerHandler;
  }

  return (Handler innerHandler) {
    return (Request request) async {
      if (request.method.toUpperCase() == 'OPTIONS') {
        return innerHandler(request);
      }
      final path = '/${request.url.path}';
      if (exemptPaths.contains(path)) {
        return innerHandler(request);
      }

      final headerToken = request.headers['x-local-token']?.trim();
      String? bearerToken;
      final authHeader = request.headers['authorization']?.trim();
      if (authHeader != null &&
          authHeader.toLowerCase().startsWith('bearer ')) {
        bearerToken = authHeader.substring(7).trim();
      }

      final provided = (headerToken != null && headerToken.isNotEmpty)
          ? headerToken
          : bearerToken;

      if (provided == null || !_constantTimeEquals(provided, token)) {
        return jsonErrorResponse(
          statusCode: 401,
          code: 'unauthorized',
          message: 'Missing or invalid local API token',
        );
      }

      return innerHandler(request);
    };
  };
}

/// Middleware enforcing JSON `Content-Type` headers on responses that do not
/// already specify a non-empty JSON content type.
Middleware jsonContentTypeMiddleware() {
  return createMiddleware(
    responseHandler: (Response response) {
      if (response.statusCode == 204 ||
          response.headers['content-type']?.contains('application/json') ==
              true) {
        return response;
      }
      return response.change(headers: jsonContentTypeHeaders);
    },
  );
}

/// Middleware catching exceptions (including [CampusException] hierarchy) and
/// returning a unified JSON error envelope.
Middleware errorMappingMiddleware() {
  return (Handler innerHandler) {
    return (Request request) async {
      try {
        return await innerHandler(request);
      } on HijackException {
        rethrow;
      } catch (error) {
        final mapped = mapErrorToHttp(error);
        return jsonErrorResponse(
          statusCode: mapped.statusCode,
          code: mapped.code,
          message: mapped.message,
        );
      }
    };
  };
}
