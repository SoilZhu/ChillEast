import 'dart:convert';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/cookie_manager.dart';
import '../../../../core/utils/app_logger.dart';

/// 校园卡认证、Cookie 管理与卡片信息持久化辅助类
class CampusCardAuthHelper {
  static const String cardInfoStorageKey = 'cached_campus_card_info';

  final _logger = AppLogger.instance;
  final Dio Function() _dioProvider;
  final AppCookieManager _cookieManager;

  CampusCardAuthHelper({
    required Dio Function() dioProvider,
    required AppCookieManager cookieManager,
  })  : _dioProvider = dioProvider,
        _cookieManager = cookieManager;

  Future<void> persistCardInfo(CampusCardInfo info) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(cardInfoStorageKey, jsonEncode(info.toJson()));
    } catch (e) {
      _logger.w('Failed to persist campus card info: $e');
    }
  }

  Future<CampusCardInfo?> loadStoredCardInfo() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final str = prefs.getString(cardInfoStorageKey);
      if (str != null && str.isNotEmpty) {
        final data = jsonDecode(str);
        if (data is Map<String, dynamic>) {
          return CampusCardInfo.fromJson(data);
        } else if (data is Map) {
          return CampusCardInfo.fromJson(Map<String, dynamic>.from(data));
        }
      }
    } catch (e) {
      _logger.w('Failed to load stored campus card info: $e');
    }
    return null;
  }

  Future<void> clearStoredCardInfo() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(cardInfoStorageKey);
    } catch (e) {
      _logger.w('Failed to clear campus card storage on logout: $e');
    }
  }

  /// 清除该业务域名的所有 Cookie（纯 HTTP：只清 Dio jar）
  Future<void> clearDomainCookies() async {
    try {
      _logger.i('🧹 Clearing fin-serv.hunau.edu.cn cookies...');
      await _cookieManager.dioCookieJar
          .delete(Uri.parse('https://fin-serv.hunau.edu.cn'));
      _logger.i('✅ Domain cookies cleared');
    } catch (e) {
      _logger.w('⚠️ Failed to clear domain cookies: $e');
    }
  }

  /// 授权并获取 OpenID（纯 HTTP，不再使用 WebView）
  Future<String?> authenticate() async {
    _logger.i('🚀 Starting HTTP authentication for Campus Card...');
    try {
      final dio = _dioProvider();

      try {
        final chaoxingCookies = await _cookieManager.dioCookieJar
            .loadForRequest(Uri.parse('https://auth.chaoxing.com/'));
        _logger.d('🔗 Chaoxing cookies for auth: ${chaoxingCookies.length}');
      } catch (_) {}

      String? url = AppConstants.campusCardUrl;
      String? referer;
      Response? lastResponse;
      for (var step = 0; step < 10 && url != null; step++) {
        final response = await dio.get(
          url,
          options: Options(
            headers: {
              'User-Agent': AppConstants.campusCardUA,
              'Accept':
                  'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,image/apng,*/*;q=0.8,application/signed-exchange;v=b3;q=0.7',
              'Accept-Language': 'zh-CN,zh;q=0.9',
              'Upgrade-Insecure-Requests': '1',
              if (referer != null) 'Referer': referer,
            },
            followRedirects: false,
            maxRedirects: 0,
            responseType: ResponseType.plain,
            validateStatus: (status) => status != null && status < 500,
          ),
        );
        final status = response.statusCode ?? 0;
        final location = response.headers.value('location') ?? '';
        final setCookies = response.headers['set-cookie'] ?? [];
        final cookieNames = setCookies
            .map((c) => c.split(';').first.split('=').first.trim())
            .where((n) => n.isNotEmpty)
            .join(',');
        final bodyLen = response.data?.toString().length ?? 0;
        _logger.d(
            '🔗 auth step $step: $status $url -> ${location.isEmpty ? '(body $bodyLen chars)' : location} [set-cookie: ${cookieNames.isEmpty ? 'none' : cookieNames}]');
        lastResponse = response;
        if (status >= 300 && status < 400 && location.isNotEmpty) {
          referer = url;
          url = Uri.parse(url).resolve(location).toString();
          if (url.contains('errorPage')) {
            _logger.w('⚠️ HTTP auth hit errorPage at step $step: $url');
            return null;
          }
          continue;
        }
        url = null;
      }

      final finalUri = lastResponse?.realUri ?? Uri.parse('');
      final body = lastResponse?.data?.toString() ?? '';
      _logger.d('🔗 HTTP auth final URL: $finalUri');

      if (CampusCardParser.isErrorOrExpiredHtml(body, realUri: finalUri)) {
        _logger.w('⚠️ HTTP auth landed on errorPage (resource limited)');
        return null;
      }

      final openid = CampusCardParser.extractOpenId(body, finalUri);
      if (openid != null && openid.isNotEmpty) {
        _logger.i('✅ HTTP auth extracted OpenID: $openid');
        return openid;
      }

      _logger.w('⚠️ HTTP auth: no openid in $finalUri');
      return null;
    } catch (e) {
      _logger.w('⚠️ HTTP auth error: $e');
      return null;
    }
  }
}
