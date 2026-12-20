import 'dart:io';

import 'package:chilleast_core/chilleast_core.dart' as core;
import 'package:dio/dio.dart';

import '../../../core/exceptions/app_exceptions.dart';
import 'package:chilleast_core/chilleast_core.dart' show PortalIdentity;

class HttpLoginResult {
  const HttpLoginResult({
    required this.cookies,
    this.profile,
    this.requestCount = 0,
    this.elapsed = Duration.zero,
  });

  final Map<Uri, List<Cookie>> cookies;
  final PortalIdentity? profile;
  final int requestCount;
  final Duration elapsed;
}

/// Thin Flutter adapter around `chilleast_core`'s pure-Dart [core.HunauAuthGateway].
class HttpLoginService {
  HttpLoginService({
    HttpClientAdapter Function()? adapterFactory,
    void Function(String message)? onProgress,
    bool directPortal = true,
  })  : _adapterFactory = adapterFactory,
        _onProgress = onProgress,
        _directPortal = directPortal;

  final HttpClientAdapter Function()? _adapterFactory;
  final void Function(String message)? _onProgress;
  final bool _directPortal;

  Future<HttpLoginResult> login(String username, String password) async {
    if (username.isEmpty || password.isEmpty) {
      throw const AuthException('账号和密码不能为空');
    }

    Dio? customDio;
    final gateway = core.HunauAuthGateway(
      directPortal: _directPortal,
      clientFactory: (jar) {
        final dio = Dio(BaseOptions(
          connectTimeout: const Duration(seconds: 10),
          sendTimeout: const Duration(seconds: 30),
          receiveTimeout: const Duration(seconds: 30),
          followRedirects: false,
          validateStatus: (_) => true,
          responseType: ResponseType.bytes,
        ));
        if (_adapterFactory != null) {
          dio.httpClientAdapter = _adapterFactory!();
        }
        customDio = dio;
        return core.CampusHttpClient(
          cookieJar: jar,
          dio: dio,
          retryPolicy: const core.HttpRetryPolicy(
            maxRetries: 1,
            maxReceiveTimeoutRetries: 0,
          ),
        );
      },
    );

    try {
      final result = await gateway.login(
        username,
        password,
        onProgress: _onProgress,
      );
      return toHttpLoginResult(result);
    } on core.AuthException catch (e) {
      throw AuthException(e.message, code: e.code);
    } on core.NetworkFailureException catch (e) {
      throw AuthException(e.message, code: e.code);
    } on core.CampusException catch (e) {
      throw AuthException(e.message, code: e.code);
    } finally {
      customDio?.close(force: true);
    }
  }

  /// Converts a [core.AuthLoginResult] and its [core.CampusCookieJar] into the
  /// `dart:io` [Cookie] map expected by [AppCookieManager.saveHttpLoginCookies].
  static HttpLoginResult toHttpLoginResult(core.AuthLoginResult result) {
    final cookies = <Uri, List<Cookie>>{};
    for (final c in result.cookieJar.allCookies) {
      final origin = Uri(scheme: 'https', host: c.domain, path: c.path);
      final ioCookie = Cookie(c.name, c.value)
        ..path = c.path
        ..secure = c.secure
        ..httpOnly = c.httpOnly
        ..expires = c.expires;
      if (!c.hostOnly) {
        ioCookie.domain = c.domain.startsWith('.') ? c.domain : '.${c.domain}';
      }
      cookies.putIfAbsent(origin, () => []).add(ioCookie);
    }
    return HttpLoginResult(
      cookies: cookies,
      profile: result.identity,
      requestCount: result.requestCount,
      elapsed: result.elapsed,
    );
  }
}
