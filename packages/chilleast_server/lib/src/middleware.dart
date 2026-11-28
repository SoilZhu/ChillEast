import 'dart:convert';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:shelf/shelf.dart';

/// Standard CORS headers allowing any custom frontend origin to call the local server.
const Map<String, String> defaultCorsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, PUT, PATCH, DELETE, OPTIONS',
  'Access-Control-Allow-Headers':
      'Origin, Content-Type, Accept, Authorization, X-Requested-With',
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

/// Builds a standardized JSON success response `{"ok": true, "data": ...}`.
Response jsonOkResponse(Object? data, {int statusCode = 200}) {
  return Response(
    statusCode,
    body: jsonEncode(<String, Object?>{
      'ok': true,
      'data': data,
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
}) {
  return Response(
    statusCode,
    body: jsonEncode(<String, Object?>{
      'ok': false,
      'error': <String, String>{
        'code': code,
        'message': message,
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
  if (error is NotFoundException) {
    return (statusCode: 404, code: error.code, message: error.message);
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

/// Middleware adding CORS headers and answering `OPTIONS` preflight requests.
Middleware corsMiddleware({
  Map<String, String> headers = defaultCorsHeaders,
}) {
  return createMiddleware(
    requestHandler: (Request request) {
      if (request.method.toUpperCase() == 'OPTIONS') {
        return Response.ok('', headers: headers);
      }
      return null;
    },
    responseHandler: (Response response) {
      return response.change(headers: headers);
    },
  );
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
