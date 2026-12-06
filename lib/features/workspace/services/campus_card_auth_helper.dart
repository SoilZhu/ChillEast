import 'dart:convert';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/cookie_manager.dart';
import '../../../core/utils/app_logger.dart';

/// 校园卡认证、Cookie 管理与卡片信息持久化辅助类（委托给 `chilleast_core`）。
class CampusCardAuthHelper {
  static const String cardInfoStorageKey =
      CampusCardGatewayImpl.cardInfoStorageKey;

  final _logger = AppLogger.instance;
  final Dio Function() _dioProvider;
  final AppCookieManager _cookieManager;

  CampusCardAuthHelper({
    required Dio Function() dioProvider,
    required AppCookieManager cookieManager,
  })  : _dioProvider = dioProvider,
        _cookieManager = cookieManager;

  CampusCardGatewayImpl _buildGateway() => CampusCardGatewayImpl(
        dio: _dioProvider(),
        keyValueStore: InMemoryKeyValueStore(),
        clearDomainCookies: clearDomainCookies,
      );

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
        if (data is Map) {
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
          .delete(Uri.parse(CampusCardGatewayImpl.defaultBaseUrl));
      _logger.i('✅ Domain cookies cleared');
    } catch (e) {
      _logger.w('⚠️ Failed to clear domain cookies: $e');
    }
  }

  /// 授权并获取 OpenID（委托给 [CampusCardGatewayImpl.authenticate]）
  Future<String?> authenticate() => _buildGateway().authenticate();
}
