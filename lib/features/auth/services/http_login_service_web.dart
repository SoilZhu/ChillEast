import 'package:chilleast_core/chilleast_core.dart' as core;
import 'package:dio/dio.dart';

import 'package:chilleast_core/chilleast_core.dart';

class HttpLoginResult {
  const HttpLoginResult({
    required this.cookies,
    this.profile,
    this.requestCount = 0,
    this.elapsed = Duration.zero,
  });

  final Map<Uri, List<dynamic>> cookies;
  final PortalIdentity? profile;
  final int requestCount;
  final Duration elapsed;
}

/// Web stub for [HttpLoginService]. On Web, authentication goes through
/// `chilleast-server` (`/api/auth/login`).
class HttpLoginService {
  HttpLoginService({
    HttpClientAdapter Function()? adapterFactory,
    void Function(String message)? onProgress,
    bool directPortal = true,
  });

  static HttpLoginResult toHttpLoginResult(core.AuthLoginResult result) {
    return HttpLoginResult(
      cookies: const <Uri, List<dynamic>>{},
      profile: result.identity,
      requestCount: result.requestCount,
      elapsed: result.elapsed,
    );
  }

  Future<HttpLoginResult> login(String username, String password) {
    throw UnsupportedError('HttpLoginService is not supported on Web.');
  }
}
