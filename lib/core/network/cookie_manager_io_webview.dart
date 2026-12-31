part of 'cookie_manager_io.dart';

extension AppCookieManagerWebViewOps on AppCookieManager {
  /// ✨ 新增：全域注入超星系 Cookie
  /// 解决详情页内部 JS 跨域请求（如请求 mooc1 或 passport2）时的权限问题
  Future<void> injectAllChaoxingCookies() async {
    if (!_initialized) await initialize();
    final domains = [
      'https://auth.chaoxing.com',
      'http://auth.chaoxing.com',
      'http://chaoxing.com',
      'https://chaoxing.com',
      'https://passport2.chaoxing.com',
      'https://passport2-api.chaoxing.com',
      'https://notice.chaoxing.com',
      'http://notice.chaoxing.com',
      'https://mooc1.chaoxing.com',
      'http://mooc1.chaoxing.com',
      'https://mooc1-api.chaoxing.com',
      'https://mooc-res2.chaoxing.com',
      'https://reserve.chaoxing.com',
      'http://reserve.chaoxing.com',
      'https://office.chaoxing.com',
      'http://office.chaoxing.com',
      'https://photo.chaoxing.com',
      'https://p.cldisk.com',
      'https://ananas.chaoxing.com',
      'https://fin-serv.hunau.edu.cn',
      'https://ehall.hunau.edu.cn',
      'https://portal.hunau.edu.cn',
    ];

    for (final domain in domains) {
      await syncCookiesToWebView(domain);
    }
    _logger.i('🚀 Global Chaoxing cookies injected to WebView');
  }

  /// 设置 Cookie 到 WebView (默认设置为 portal 域名)
  Future<void> setCookieToWebView(
    String name,
    String value, {
    String? domain,
    String? path,
  }) async {
    if (!_initialized) await initialize();

    try {
      final targetDomain = domain ?? 'portal.hunau.edu.cn';
      final targetUrl = 'https://$targetDomain';

      await _webViewCookieManager.setCookie(
        url: webview.WebUri(targetUrl),
        name: name,
        value: value,
        domain: domain ?? targetDomain,
        path: path ?? '/',
      );

      _logger.d('Set cookie $name to WebView ($targetDomain)');
    } catch (e) {
      _logger.e('Failed to set cookie to WebView: $e');
      throw CookieException('设置 WebView Cookie 失败: $e');
    }
  }

  /// 同时设置 Cookie 到 Dio 和 WebView
  Future<void> setCookie({
    required String url,
    required String name,
    required String value,
    String? domain,
    String? path,
  }) async {
    if (!_initialized) await initialize();

    try {
      // 1. 设置到 Dio
      final dioUri = Uri.parse(url);
      final ioCookie = io.Cookie(name, value);
      ioCookie.domain = domain ?? dioUri.host;
      ioCookie.path = path ?? '/';
      await _dioCookieJar.saveFromResponse(dioUri, [ioCookie]);

      // 2. 设置到 WebView
      await _webViewCookieManager.setCookie(
        url: webview.WebUri(url),
        name: name,
        value: value,
        domain: domain ?? ioCookie.domain,
        path: path ?? '/',
      );

      _logger.d('✅ Cookie $name synced to both Dio and WebView');
    } catch (e) {
      _logger.e('Failed to set cookie: $e');
    }
  }

  /// 从 Dio CookieJar 中获取特定域名的 Cookie 值
  Future<String?> getCookieValue(String url, String name) async {
    if (!_initialized) await initialize();
    try {
      final cookies = await _dioCookieJar.loadForRequest(Uri.parse(url));
      for (final cookie in cookies) {
        if (cookie.name == name) {
          return cookie.value;
        }
      }
    } catch (e) {
      _logger.w('⚠️ Failed to get cookie $name for $url: $e');
    }
    return null;
  }

  /// 销毁 CookieManager
  Future<void> dispose() async {
    try {
      if (_initialized) {
        await _dioCookieJar.deleteAll();
        await _webViewCookieManager.deleteAllCookies();
      }
      _initialized = false;
      _initFuture = null;
      _logger.i('AppCookieManager disposed');
    } catch (e) {
      _logger.e('Failed to dispose AppCookieManager: $e');
    }
  }
}
