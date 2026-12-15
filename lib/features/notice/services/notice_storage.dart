import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/utils/app_logger.dart';
import 'package:chilleast_core/chilleast_core.dart';

/// 通知列表本地缓存，避免冷启动或弱网进入通知页时直接显示空状态。
class NoticeStorage {
  static const String _cachedItemsKey = 'cached_notice_items';
  static final _logger = AppLogger.instance;

  static Future<List<MessageModel>> getCachedItems() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonListStr = prefs.getString(_cachedItemsKey);
      if (jsonListStr != null && jsonListStr.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(jsonListStr);
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(MessageModel.fromJson)
            .toList();
      }
      return [];
    } catch (e) {
      _logger.w('⚠️ Failed to read cached notices: $e');
      return [];
    }
  }

  static Future<void> saveItems(List<MessageModel> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _cachedItemsKey,
        jsonEncode(items.map((e) => e.toJson()).toList()),
      );
      _logger.d('💾 Saved ${items.length} notices to local cache');
    } catch (e) {
      _logger.e('❌ Failed to save notices to cache: $e');
    }
  }

  static Future<void> clearItems() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_cachedItemsKey);
      _logger.d('🗑️ Cleared notices from local cache');
    } catch (e) {
      _logger.e('❌ Failed to clear notices cache: $e');
    }
  }
}
