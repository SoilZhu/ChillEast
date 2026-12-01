import 'package:chilleast_core/chilleast_core.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'middleware.dart';
import 'request_helpers.dart';

/// Registers authentication HTTP endpoints on [router] backed by
/// [sessionManager].
///
/// Routes align with `chilleast-browser`'s `/api/auth/*` contract:
/// - `POST /api/auth/login`
/// - `GET /api/auth/profile`
/// - `POST /api/auth/logout`
void registerAuthRoutes(Router router, CampusSessionManager sessionManager) {
  final handler = _AuthRouteHandler(sessionManager);
  router.post('/api/auth/login', handler.handleLogin);
  router.get('/api/auth/profile', handler.handleProfile);
  router.post('/api/auth/logout', handler.handleLogout);
}

class _AuthRouteHandler {
  const _AuthRouteHandler(this._sessionManager);

  final CampusSessionManager _sessionManager;

  Future<Response> handleLogin(Request request) async {
    final body = await readJsonBody(request);
    final oaId =
        optionalStringField(body, 'oaId') ?? optionalStringField(body, 'username');
    final oaKey =
        optionalStringField(body, 'oaKey') ?? optionalStringField(body, 'password');

    if (oaId == null || oaKey == null) {
      throw const BadRequestException(
        '请输入学工号与密码',
        code: 'missing_credentials',
      );
    }

    final result = await _sessionManager.loginWithCredentials(oaId, oaKey);
    final identity = result.identity ?? _sessionManager.identity;

    return jsonOkResponse(
      <String, Object?>{
        'student': <String, Object?>{
          'username': identity?.username ?? oaId,
          'realName': identity?.realName ?? '同学',
          if (identity?.userId != null) 'userId': identity!.userId,
        },
      },
      extra: const <String, Object?>{'message': '登录成功'},
    );
  }

  Future<Response> handleProfile(Request request) async {
    final result = await _sessionManager.ensureAuthenticated();
    final identity = result.identity ?? _sessionManager.identity;
    if (identity == null && !_sessionManager.hasActiveCookies) {
      throw const UnauthorizedException('未登录或会话凭据已过期，请重新登录');
    }

    return jsonOkResponse(<String, Object?>{
      'username': identity?.username ?? '',
      'realName': identity?.realName ?? '同学',
      if (identity?.userId != null) 'userId': identity!.userId,
    });
  }

  Future<Response> handleLogout(Request request) async {
    await _sessionManager.clearSession(clearCredentials: true);
    return jsonOkResponse(const <String, Object?>{
      'message': '已安全退出登录',
    });
  }
}
