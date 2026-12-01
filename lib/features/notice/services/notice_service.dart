import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/adapters/host_ports_adapters.dart';
import '../../../core/network/cookie_manager.dart';
import '../../../core/network/dio_client.dart';

final noticeServiceProvider = Provider<NoticeService>((ref) => NoticeService(
      dioClient: ref.watch(dioClientProvider),
      cookieManager: ref.watch(appCookieManagerProvider),
    ));

/// 通知公告服务（委托给 `chilleast_core` 的 [NoticeGatewayImpl]）。
class NoticeService {
  final DioClient _dioClient;
  // Kept for constructor compatibility with callers/tests.
  // ignore: unused_field
  final AppCookieManager _cookieManager;
  NoticeGatewayImpl? _gatewayCache;

  NoticeService({
    DioClient? dioClient,
    AppCookieManager? cookieManager,
  })  : _dioClient = dioClient ?? DioClient(),
        _cookieManager = cookieManager ?? AppCookieManager();

  NoticeGatewayImpl get _gateway => _gatewayCache ??= NoticeGatewayImpl(
        dio: _dioClient.dio,
        logger: appCampusLogger,
      );

  /// 获取通知列表 (超星原生方案 - 稳定版)
  Future<NoticeResult> fetchMessageList({String? lastValue}) =>
      _gateway.fetchMessageList(lastValue: lastValue);

  /// 计算未读通知数量
  Future<int> getUnreadCount(List<MessageModel> messages) async {
    return messages.where((m) => !m.isRead).length;
  }

  /// 获取通知详情
  Future<Map<String, dynamic>> fetchNoticeDetail(String uuid) =>
      _gateway.fetchNoticeDetail(uuid);

  /// 标记通知已读
  Future<void> setNoticeRead(String noticeId) =>
      _gateway.setNoticeRead(noticeId);
}
