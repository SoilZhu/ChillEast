import 'package:meta/meta.dart';

/// Base exception thrown by campus service gateways.
@immutable
class CampusException implements Exception {
  const CampusException(
    this.message, {
    this.code,
    this.cause,
    this.stackTrace,
  });

  /// Human-readable error description.
  final String message;

  /// Optional upstream or transport error code.
  final String? code;

  /// Optional underlying exception or error object.
  final Object? cause;

  /// Optional stack trace captured at the failure boundary.
  final StackTrace? stackTrace;

  @override
  String toString() =>
      code != null ? '$runtimeType($code): $message' : '$runtimeType: $message';
}

/// Thrown when the upstream session/OpenID has expired and re-authentication
/// did not recover a valid session.
@immutable
class SessionExpiredException extends CampusException {
  const SessionExpiredException([
    super.message = 'Session expired',
    String? code,
    Object? cause,
    StackTrace? stackTrace,
  ]) : super(code: code, cause: cause, stackTrace: stackTrace);
}

/// Thrown when the host has no valid authorization context (e.g. missing
/// `openid` or `idserial`).
@immutable
class AuthorizationException extends CampusException {
  const AuthorizationException([
    super.message = 'Unauthorized',
    String? code,
    Object? cause,
    StackTrace? stackTrace,
  ]) : super(code: code, cause: cause, stackTrace: stackTrace);
}

/// Thrown when CIMS/CAS or subsystem authentication fails (e.g. invalid
/// credentials, captcha required, or untrusted redirect).
@immutable
class AuthException extends CampusException {
  const AuthException([
    super.message = 'Authentication failed',
    String? code,
    Object? cause,
    StackTrace? stackTrace,
  ]) : super(code: code, cause: cause, stackTrace: stackTrace);
}

/// Thrown when the upstream server returns an unexpected payload structure
/// that violates the expected API contract.
@immutable
class UpstreamChangedException extends CampusException {
  const UpstreamChangedException([
    super.message = 'Upstream response format changed',
    String? code,
    Object? cause,
    StackTrace? stackTrace,
  ]) : super(code: code, cause: cause, stackTrace: stackTrace);
}

/// Thrown when an HTTP or transport failure prevents completing the request.
@immutable
class NetworkFailureException extends CampusException {
  const NetworkFailureException([
    super.message = 'Network request failed',
    String? code,
    Object? cause,
    StackTrace? stackTrace,
  ]) : super(code: code, cause: cause, stackTrace: stackTrace);
}
