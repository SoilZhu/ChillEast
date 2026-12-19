import 'dart:convert';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/utils/app_logger.dart';

/// 进行中办事工单本地缓存（首页“办事工单”展示用）。
/// 由于 `EhallOrderItem` 不保存原始 JSON，这里仅持久化首页与详情跳转所需字段。
class EhallOrderCacheStorage {
  static const String _cachedItemsKey = 'cached_ongoing_ehall_order_items';
  static final _logger = AppLogger.instance;

  static Map<String, dynamic> _encodeItem(EhallOrderItem item) {
    return {
      'id': item.id,
      'type': item.type,
      'code': item.code,
      'title': item.title,
      'serviceCatalogName': item.serviceCatalogName,
      'flowStatusName': item.flowStatusName,
      'flowStatusDisplayName': item.flowStatusDisplayName,
      'processInstanceId': item.processInstanceId,
      'createTimeMs': item.createTime?.millisecondsSinceEpoch,
      'startTimeMs': item.startTime?.millisecondsSinceEpoch,
    };
  }

  static EhallOrderItem? _decodeItem(Map<String, dynamic> json) {
    final id = (json['id'] ?? '').toString();
    if (id.isEmpty) return null;
    DateTime? parseMs(dynamic raw) {
      if (raw is int && raw > 0) {
        return DateTime.fromMillisecondsSinceEpoch(raw);
      }
      return null;
    }

    return EhallOrderItem(
      id: id,
      type: (json['type'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      serviceCatalogName: (json['serviceCatalogName'] ?? '').toString(),
      flowStatusName: (json['flowStatusName'] ?? '').toString(),
      flowStatusDisplayName: (json['flowStatusDisplayName'] ?? '').toString(),
      processInstanceId: (json['processInstanceId'] ?? '').toString(),
      createTime: parseMs(json['createTimeMs']),
      startTime: parseMs(json['startTimeMs']),
    );
  }

  static Future<List<EhallOrderItem>> getCachedItems() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonListStr = prefs.getString(_cachedItemsKey);
      if (jsonListStr == null || jsonListStr.isEmpty) return [];
      final List<dynamic> decoded = jsonDecode(jsonListStr);
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(_decodeItem)
          .whereType<EhallOrderItem>()
          .toList();
    } catch (e) {
      _logger.w('⚠️ Failed to read cached ehall orders: $e');
      return [];
    }
  }

  static Future<void> saveItems(List<EhallOrderItem> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = items.map(_encodeItem).toList();
      await prefs.setString(_cachedItemsKey, jsonEncode(encoded));
      _logger.d('💾 Saved ${items.length} ehall orders to local cache');
    } catch (e) {
      _logger.e('❌ Failed to save ehall orders to cache: $e');
    }
  }

  static Future<void> clearItems() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_cachedItemsKey);
      _logger.d('🗑️ Cleared ehall orders from local cache');
    } catch (e) {
      _logger.e('❌ Failed to clear ehall orders cache: $e');
    }
  }
}
