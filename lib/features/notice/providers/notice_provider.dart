import 'dart:async';
import 'package:chilleast_core/chilleast_core.dart' show SessionExpiredException;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/state/session_lifecycle_registry.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../services/notice_service.dart';
import '../services/notice_storage.dart';

class NoticeState {
  static const _sentinel = Object();

  final List<MessageModel> messages;
  final bool isLoading;
  final bool isLoadingMore;
  final bool hasMore;
  final bool hasLoaded;
  final String? nextLastValue;
  final String? errorMessage;

  NoticeState({
    this.messages = const [],
    this.isLoading = false,
    this.isLoadingMore = false,
    this.hasMore = true,
    this.hasLoaded = false,
    this.nextLastValue,
    this.errorMessage,
  });

  NoticeState copyWith({
    List<MessageModel>? messages,
    bool? isLoading,
    bool? isLoadingMore,
    bool? hasMore,
    bool? hasLoaded,
    Object? nextLastValue = _sentinel,
    Object? errorMessage = _sentinel,
  }) {
    return NoticeState(
      messages: messages ?? this.messages,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      hasMore: hasMore ?? this.hasMore,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      nextLastValue: identical(nextLastValue, _sentinel)
          ? this.nextLastValue
          : (nextLastValue as String?),
      errorMessage: identical(errorMessage, _sentinel)
          ? this.errorMessage
          : (errorMessage as String?),
    );
  }
}

class NoticeNotifier extends Notifier<NoticeState> {
  NoticeService get _service => ref.read(noticeServiceProvider);
  final Logger _logger = Logger();
  bool _disposed = false;
  bool get _mounted => !_disposed;

  @override
  NoticeState build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);

    Future.microtask(_init);

    // 仅监听认证布尔态变化，登录完成第一时间自动刷新通知
    ref.listen<bool>(isAuthenticatedProvider, (previous, next) {
      if (previous != true && next) {
        _logger.i('🔐 Login success detected, auto-refreshing notices...');
        refresh();
      }
    });

    return NoticeState();
  }

  Future<void> _init() async {
    final cached = await NoticeStorage.getCachedItems();
    if (!_mounted) return;
    if (cached.isNotEmpty && state.messages.isEmpty) {
      state = state.copyWith(messages: cached);
    }

    if (ref.read(isAuthenticatedProvider)) {
      await refresh();
    }
  }

  Future<void> refresh() async {
    if (state.isLoading) return;

    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      nextLastValue: null,
      hasMore: true,
    );

    try {
      final result = await _fetchWithSessionRetry();
      if (!_mounted) return;
      await NoticeStorage.saveItems(result.messages);
      if (!_mounted) return;
      state = state.copyWith(
        messages: result.messages,
        nextLastValue: result.nextLastValue,
        hasMore: result.hasMore,
        hasLoaded: true,
        isLoading: false,
        errorMessage: null,
      );
      _logger.i('Notice refreshed: ${result.messages.length} messages');
    } catch (e) {
      if (!_mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString(),
      );
      _logger.e('Failed to refresh notices: $e');
    }
  }

  Future<NoticeResult> _fetchWithSessionRetry({String? lastValue}) async {
    try {
      return await _service.fetchMessageList(lastValue: lastValue);
    } on SessionExpiredException {
      // 门户会话有效但超星会话可能已过期，尝试静默重登一次再拉取
      _logger.w('⚠️ Chaoxing notice session expired, attempting silent re-login...');
      final authGateway =
          ref.read(sessionLifecycleHooksProvider).resolveAuthGateway(ref);
      await authGateway.silentLogin();
      return await _service.fetchMessageList(lastValue: lastValue);
    }
  }

  String _messageKey(MessageModel message) =>
      message.idCode.isNotEmpty ? 'id:${message.idCode}' : 'uuid:${message.uuid}';

  Future<void> loadMore() async {
    if (state.isLoading ||
        state.isLoadingMore ||
        !state.hasMore ||
        !state.hasLoaded) {
      return;
    }

    final currentCursor = state.nextLastValue;
    state = state.copyWith(isLoadingMore: true);

    try {
      final result = await _fetchWithSessionRetry(lastValue: currentCursor);
      if (!_mounted) return;

      final seen = state.messages.map(_messageKey).toSet();
      final merged = <MessageModel>[...state.messages];
      var addedCount = 0;
      for (final msg in result.messages) {
        if (seen.add(_messageKey(msg))) {
          merged.add(msg);
          addedCount++;
        }
      }

      final cursorStuck = result.nextLastValue != null &&
          result.nextLastValue!.isNotEmpty &&
          result.nextLastValue == currentCursor;
      final hasMore = result.hasMore &&
          result.messages.isNotEmpty &&
          !cursorStuck;

      state = state.copyWith(
        messages: merged,
        nextLastValue: result.nextLastValue,
        hasMore: hasMore,
        isLoadingMore: false,
      );
      _logger.i(
        'Notice loaded more: ${result.messages.length} fetched, $addedCount new (hasMore=$hasMore)',
      );
    } catch (e) {
      if (!_mounted) return;
      state = state.copyWith(isLoadingMore: false);
      _logger.e('Failed to load more notices: $e');
    }
  }
  
  void markAsRead(
    String idCode, {
    String? createrPic,
    int? createrPuid,
  }) {
    final updated = state.messages.map((m) {
      if (m.idCode == idCode || m.uuid == idCode) {
        // 创建一个新的 MessageModel 实例并标记为已读，同时回填头像元数据
        return MessageModel(
          idCode: m.idCode,
          title: m.title,
          content: m.content,
          createrName: m.createrName,
          sendTime: m.sendTime,
          isRead: true,
          hasRedDot: false,
          countAll: m.countAll,
          countRead: m.countRead,
          uuid: m.uuid,
          createrPic: (createrPic != null && createrPic.isNotEmpty)
              ? createrPic
              : m.createrPic,
          createrPuid: createrPuid ?? m.createrPuid,
        );
      }
      return m;
    }).toList();
    state = state.copyWith(messages: updated);
    unawaited(NoticeStorage.saveItems(updated));
  }
  
  void clear() {
    unawaited(NoticeStorage.clearItems());
    state = NoticeState();
  }
}

final noticeProvider =
    NotifierProvider<NoticeNotifier, NoticeState>(NoticeNotifier.new);
