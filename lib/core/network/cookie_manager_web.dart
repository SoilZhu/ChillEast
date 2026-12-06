import 'package:chilleast_core/chilleast_core.dart' as core;
import 'package:dio/dio.dart' as dio;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';

import '../adapters/host_ports_adapters.dart';

final appCookieManagerProvider = Provider<AppCookieManager>((ref) {
  final api = ref.watch(campusApiProvider);
  return AppCookieManager(
    campusCookieJar: api.cookieJar,
    keyValueStore: ref.watch(keyValueStoreProvider),
    onPersist: api.sessionManager.persistCookies,
  );
});

/// Web stub for [AppCookieManager]. On Web, API calls go through
/// `chilleast-server` with `X-Client-Session` rather than local CookieJars.
class AppCookieManager {
  AppCookieManager({
    Logger? logger,
    core.CampusCookieJar? campusCookieJar,
    core.KeyValueStore? keyValueStore,
    Future<void> Function()? onPersist,
  });

  Future<void> initialize() async {}

  dio.Interceptor? createDioCookieInterceptor() => null;

  Future<void> clearDomainCookies(String url) async {}

  Future<void> clearSsoCookies() async {}

  Future<void> saveHttpLoginCookies(
    Map<Uri, List<dynamic>> cookies, {
    void Function(String)? onProgress,
  }) async {}

  Future<void> clearAllCookies() async {}

  Future<int> syncCookiesFromWebViewUrl(String url) async => 0;

  Future<void> syncMultiDomainCookiesFromWebView([String? currentUrl]) async {}

  Future<void> syncCookiesToWebView(String url) async {}

  Future<void> injectAllChaoxingCookies() async {}

  Future<void> setCookieToWebView(
    String name,
    String value, {
    String? domain,
    String? path,
  }) async {}

  Future<void> setCookie({
    required String url,
    required String name,
    required String value,
    String? domain,
    String? path,
  }) async {}

  Future<String?> getCookieValue(String url, String name) async => null;

  Future<void> dispose() async {}
}
