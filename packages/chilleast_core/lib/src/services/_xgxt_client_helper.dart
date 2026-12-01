import 'dart:convert';

import 'package:dio/dio.dart';

import '../contracts/campus_exception.dart';
import '_single_flight.dart';

/// Shared helper for XGXT (`xgxt.hunau.edu.cn`) services.
class XgxtClientHelper {
  XgxtClientHelper({
    required Future<void> Function()? reauthenticate,
    required Future<void> Function()? xgxtRelogin,
  })  : _reauthenticate = reauthenticate,
        _xgxtRelogin = xgxtRelogin;

  static const String defaultBaseUrl = 'https://xgxt.hunau.edu.cn';

  final Future<void> Function()? _reauthenticate;
  final Future<void> Function()? _xgxtRelogin;

  late final SingleFlightCoordinator _coordinator = SingleFlightCoordinator(
    establishSession: ({required bool force}) => _relogin(),
  );

  static bool needsRelogin(Response<dynamic> response) {
    final status = response.statusCode ?? 0;
    if (status == 301 ||
        status == 302 ||
        status == 303 ||
        status == 307 ||
        status == 308) {
      return true;
    }
    final data = response.data;
    if (data is String) {
      final head = data.length > 2048 ? data.substring(0, 2048) : data;
      if (head.contains('<html') || head.contains('cas/login')) return true;
    }
    return false;
  }

  Future<Response<dynamic>> runWithAuth(
    Future<Response<dynamic>> Function() task,
  ) {
    return _coordinator.runWithSessionRetry(
      task,
      ensureBeforeRun: false,
      shouldRetryResult: needsRelogin,
    );
  }

  Future<void> _relogin() async {
    final reauthenticate = _reauthenticate;
    if (reauthenticate != null) {
      try {
        await reauthenticate();
      } catch (e, st) {
        throw SessionExpiredException(
          '统一认证已过期,请返回个人中心重新登录',
          null,
          e,
          st,
        );
      }
    }
    final xgxtRelogin = _xgxtRelogin;
    if (xgxtRelogin == null) {
      throw const SessionExpiredException('学工系统登录已失效,请返回个人中心重新登录后重试');
    }
    try {
      await xgxtRelogin();
    } on CampusException {
      rethrow;
    } catch (e, st) {
      throw SessionExpiredException(
        '学工系统登录已失效,请返回个人中心重新登录后重试',
        null,
        e,
        st,
      );
    }
  }

  static dynamic decodeJson(Response<dynamic> response, String errorMessage) {
    final data = response.data;
    if (data is String) {
      try {
        return jsonDecode(data);
      } catch (_) {}
    } else if (data != null) {
      return data;
    }
    throw UpstreamChangedException(errorMessage);
  }

  static Map<String, dynamic> decodeObject(
    Response<dynamic> response,
    String errorMessage,
  ) {
    final decoded = decodeJson(response, errorMessage);
    if (decoded is Map<String, dynamic>) return decoded;
    if (decoded is Map) return Map<String, dynamic>.from(decoded);
    throw UpstreamChangedException(errorMessage);
  }
}
