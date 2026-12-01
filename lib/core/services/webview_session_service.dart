import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../constants/app_constants.dart';
import '../network/cookie_manager.dart';

/// Riverpod provider for [WebViewSessionService].
final webViewSessionServiceProvider = Provider<WebViewSessionService>((ref) {
  return WebViewSessionService(
    cookieManager: ref.watch(appCookieManagerProvider),
  );
});

/// Encapsulates WebView cookie/session synchronization so UI widgets and screens
/// do not instantiate or call [AppCookieManager] directly.
class WebViewSessionService {
  final AppCookieManager _cookieManager;

  WebViewSessionService({AppCookieManager? cookieManager})
      : _cookieManager = cookieManager ?? AppCookieManager();

  /// Injects all persisted Chaoxing cookies into the WebView cookie store.
  Future<void> prepareChaoxingSession() {
    return _cookieManager.injectAllChaoxingCookies();
  }

  /// Syncs the required cookies into WebView before loading [url].
  Future<void> prepareSessionForUrl(String url) async {
    if (url.contains('chaoxing.com')) {
      await _cookieManager.injectAllChaoxingCookies();
      return;
    }

    // 快速同步当前目标 URL 与 SSO 的必要 Cookie（毫秒级，避免 20+ 域名全量串行扫描阻塞首屏）
    await _cookieManager.syncCookiesToWebView(url);
    if (url.contains('hunau.edu.cn')) {
      await _cookieManager.syncCookiesToWebView(AppConstants.ssoBaseUrl);
    }
  }

  /// Syncs multi-domain cookies from WebView back to the shared cookie jar.
  Future<void> syncSessionFromWebView() {
    return _cookieManager.syncMultiDomainCookiesFromWebView();
  }
}
