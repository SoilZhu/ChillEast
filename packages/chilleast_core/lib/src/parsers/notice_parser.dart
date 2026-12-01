import '../contracts/campus_exception.dart';
import '../models/notice_models.dart';

/// Pure-Dart parser for Chaoxing notice API JSON payloads.
class NoticeParser {
  NoticeParser._();

  /// Parses `/pc/notice/getNoticeList` JSON response into [NoticeResult].
  static NoticeResult parseNoticeListJson(Map<String, dynamic> data) {
    final notices = data['notices'];
    if (notices is! Map) {
      final errorMsg = data['errorMsg']?.toString();
      if (errorMsg != null && errorMsg.isNotEmpty) {
        throw NetworkFailureException('API 返回错误: $errorMsg');
      }
      return const NoticeResult(messages: [], hasMore: false);
    }

    final noticesMap = notices.cast<String, dynamic>();
    final list = noticesMap['list'] as List<dynamic>?;
    if (list == null || list.isEmpty) {
      return const NoticeResult(messages: [], hasMore: false);
    }

    final nextLastValue = noticesMap['lastGetId']?.toString();
    final messages = list
        .whereType<Map>()
        .map((item) => MessageModel.fromChaoxingJson(item.cast<String, dynamic>()))
        .toList();

    return NoticeResult(
      messages: messages,
      nextLastValue: nextLastValue,
      hasMore: nextLastValue != null && nextLastValue.isNotEmpty,
    );
  }

  /// Parses `/pc/notice/{uuid}/getNoticeDetail` JSON response.
  static Map<String, dynamic> parseNoticeDetailJson(Map<String, dynamic> data) {
    if (data['status'] != true) {
      throw const NetworkFailureException('API 返回详情加载失败');
    }
    final msg = data['msg'];
    if (msg is! Map) {
      throw const UpstreamChangedException('详情数据为空');
    }
    return msg.cast<String, dynamic>();
  }
}
