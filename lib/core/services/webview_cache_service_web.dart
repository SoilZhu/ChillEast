/// Web no-op stub for [WebViewCacheService].
class WebViewCacheService {
  static Future<void> clearCache({
    bool includeCookies = false,
    bool includeDiskFiles = false,
    bool clearStorage = false,
  }) async {}

  static Future<int> getEstimatedCacheSize() async => 0;

  static Future<void> autoPruneCacheOnStartup() async {}
}
