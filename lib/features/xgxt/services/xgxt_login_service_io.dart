import 'dart:io' as io;

import 'package:chilleast_core/chilleast_core.dart' as core;
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/exceptions/app_exceptions.dart';
import '../../../core/network/cookie_manager.dart';
import '../../../core/network/dio_client.dart';

final xgxtLoginServiceProvider = Provider<XgxtLoginService>((ref) {
  return XgxtLoginService(
    dioClient: ref.watch(dioClientProvider),
    cookieManager: ref.watch(appCookieManagerProvider),
  );
});

/// 学工系统登录服务 — 委托 `chilleast_core` 的 [core.HunauAuthGateway.exchangeCasTicket]
/// 完成 CAS 票据交换，并将结果 Cookie 同步到 [AppCookieManager]。
class XgxtLoginService {
  XgxtLoginService({
    DioClient? dioClient,
    AppCookieManager? cookieManager,
    core.AuthGateway? authGateway,
  })  : _dioClient = dioClient ?? DioClient(),
        _cookieManager = cookieManager ?? AppCookieManager(),
        _authGateway = authGateway ?? core.HunauAuthGateway();

  final DioClient _dioClient;
  final AppCookieManager _cookieManager;
  final core.AuthGateway _authGateway;
  final Logger _logger = Logger();

  /// 执行学工系统 CAS 登录流程
  Future<void> performXgxtCasLogin() async {
    try {
      _logger.i('🎓 Starting XGXT CAS login via chilleast_core...');
      final jar = core.CampusCookieJar();

      // Seed SSO cookies from AppCookieManager's PersistCookieJar so
      // CampusHttpClient carries the active TGC.
      final ssoUri = Uri.parse(AppConstants.ssoLoginUrl);
      final existingSso =
          await _cookieManager.dioCookieJar.loadForRequest(ssoUri);
      jar.setCookies(existingSso.map((c) => _toCoreCookie(c, ssoUri.host)));

      final client = _dioClient.asCampusHttpClient(cookieJar: jar);
      await _authGateway.exchangeCasTicket(
        client,
        serviceUri: Uri.parse(AppConstants.xgxtCasUrl),
        expectedHost: Uri.parse(AppConstants.xgxtBaseUrl).host,
        sessionCookieName: 'JSESSIONID',
      );

      // Persist newly acquired XGXT cookies back into PersistCookieJar.
      final xgxtUri = Uri.parse(AppConstants.xgxtBaseUrl);
      final xgxtCookies = jar.cookiesFor(xgxtUri).map(_toIoCookie).toList();
      if (xgxtCookies.isNotEmpty) {
        await _cookieManager.dioCookieJar.saveFromResponse(xgxtUri, xgxtCookies);
      }

      _logger.i('✅ XGXT CAS login successful, JSESSIONID acquired');
    } on core.SessionExpiredException catch (e) {
      throw NetworkException(e.message);
    } on core.CampusException catch (e) {
      throw NetworkException(e.message, code: e.code);
    } on DioException catch (e) {
      _logger.e('❌ Dio error during XGXT CAS login: ${e.message}');
      if (e.response?.statusCode == 401) {
        throw const NetworkException('未登录或登录已过期，请重新登录');
      }
      throw NetworkException('网络请求失败: ${e.message}');
    } catch (e) {
      if (e is NetworkException) rethrow;
      _logger.e('❌ Unexpected error during XGXT CAS login: $e');
      throw NetworkException('学工系统登录失败: $e');
    }
  }

  /// 访问学工系统主页 (需要先执行 CAS 登录)
  Future<Response> fetchXgxtHomePage() async {
    try {
      _logger.i('🏠 Fetching XGXT home page...');
      final response = await _dioClient.dio.get(
        AppConstants.xgxtWapUrl,
        options: Options(
          headers: {
            'Accept':
                'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
          },
        ),
      );
      if (response.statusCode == 200) {
        _logger.i('✅ Successfully fetched XGXT home page');
        return response;
      }
      throw NetworkException('获取学工主页失败: HTTP ${response.statusCode}');
    } on DioException catch (e) {
      _logger.e('❌ Failed to fetch XGXT home page: $e');
      rethrow;
    }
  }

  static core.CampusCookie _toCoreCookie(io.Cookie c, String fallbackHost) {
    final domain =
        (c.domain ?? fallbackHost).replaceFirst(RegExp(r'^\.+'), '').toLowerCase();
    return core.CampusCookie(
      name: c.name,
      value: c.value,
      domain: domain,
      path: c.path ?? '/',
      hostOnly: c.domain == null,
      expires: c.expires?.toUtc(),
      secure: c.secure,
      httpOnly: c.httpOnly,
    );
  }

  static io.Cookie _toIoCookie(core.CampusCookie c) {
    final cookie = io.Cookie(c.name, c.value)
      ..path = c.path
      ..secure = c.secure
      ..httpOnly = c.httpOnly
      ..expires = c.expires;
    if (!c.hostOnly) {
      cookie.domain = c.domain;
    }
    return cookie;
  }
}
