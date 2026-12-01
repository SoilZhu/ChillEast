import 'dart:convert';

import 'package:shelf/shelf.dart';

import 'middleware.dart';

/// Reads and decodes a JSON object from [request].
///
/// Throws [BadRequestException] with code `invalid_json` if the body is empty,
/// malformed JSON, or not a JSON object.
Future<Map<String, dynamic>> readJsonBody(Request request) async {
  final raw = await request.readAsString();
  if (raw.trim().isEmpty) {
    throw const BadRequestException(
      'Request body must be a JSON object',
      code: 'invalid_json',
    );
  }
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException catch (e) {
    throw BadRequestException(
      'Invalid JSON request body: ${e.message}',
      code: 'invalid_json',
    );
  }
  if (decoded is! Map<String, dynamic>) {
    throw const BadRequestException(
      'Request body must be a JSON object',
      code: 'invalid_json',
    );
  }
  return decoded;
}

/// Returns a trimmed query parameter value, or `null` if absent/empty.
String? optionalQueryParam(Request request, String name) {
  final value = request.url.queryParameters[name]?.trim();
  if (value == null || value.isEmpty) {
    return null;
  }
  return value;
}

/// Returns a required trimmed query parameter value, throwing
/// [BadRequestException] if missing or empty.
String requireQueryParam(Request request, String name) {
  final value = optionalQueryParam(request, name);
  if (value == null) {
    throw BadRequestException('Missing required query parameter: $name');
  }
  return value;
}

/// Parses an optional integer query parameter, clamping or validating bounds.
int? optionalIntQueryParam(
  Request request,
  String name, {
  int? min,
  int? max,
}) {
  final raw = optionalQueryParam(request, name);
  if (raw == null) {
    return null;
  }
  final parsed = int.tryParse(raw);
  if (parsed == null) {
    throw BadRequestException(
      'Invalid integer query parameter "$name": $raw',
    );
  }
  if (min != null && parsed < min) {
    throw BadRequestException(
      'Query parameter "$name" must be >= $min',
    );
  }
  if (max != null && parsed > max) {
    throw BadRequestException(
      'Query parameter "$name" must be <= $max',
    );
  }
  return parsed;
}

/// Parses an optional boolean query parameter (`true`/`false`/`1`/`0`).
bool optionalBoolQueryParam(
  Request request,
  String name, {
  bool defaultValue = false,
}) {
  final raw = optionalQueryParam(request, name)?.toLowerCase();
  if (raw == null) {
    return defaultValue;
  }
  if (raw == 'true' || raw == '1') {
    return true;
  }
  if (raw == 'false' || raw == '0') {
    return false;
  }
  throw BadRequestException(
    'Invalid boolean query parameter "$name": $raw',
  );
}

/// Extracts an optional trimmed string field from a JSON body map.
String? optionalStringField(Map<String, dynamic> body, String key) {
  final value = body[key];
  if (value == null) {
    return null;
  }
  if (value is! String) {
    throw BadRequestException('Field "$key" must be a string');
  }
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

/// Extracts a required non-empty trimmed string field from a JSON body map.
String requireStringField(
  Map<String, dynamic> body,
  String key, {
  String code = 'bad_request',
}) {
  final value = body[key];
  if (value is! String || value.trim().isEmpty) {
    throw BadRequestException('Missing required field: $key', code: code);
  }
  return value.trim();
}
