import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/adapters/host_ports_adapters.dart';

final noticeServiceProvider = Provider<NoticeService>((ref) => NoticeService(
      gateway: ref.watch(campusApiProvider).notices,
    ));

/// 通知公告服务（委托给 `chilleast_core` 的 [NoticeGateway]）。
class NoticeService {
  final NoticeGateway? _gateway;

  NoticeService({NoticeGateway? gateway}) : _gateway = gateway;

  NoticeGateway get _resolvedGateway =>
      _gateway ??
      (throw StateError('NoticeService requires an injected NoticeGateway'));

  /// 获取通知列表 (超星原生方案 - 稳定版)
  Future<NoticeResult> fetchMessageList({String? lastValue}) =>
      _resolvedGateway.fetchMessageList(lastValue: lastValue);

  /// 计算未读通知数量
  Future<int> getUnreadCount(List<MessageModel> messages) async {
    return messages.where((m) => !m.isRead).length;
  }

  /// 获取通知详情
  Future<Map<String, dynamic>> fetchNoticeDetail(String uuid) =>
      _resolvedGateway.fetchNoticeDetail(uuid);

  /// 标记通知已读
  Future<void> setNoticeRead(String noticeId) =>
      _resolvedGateway.setNoticeRead(noticeId);
}
