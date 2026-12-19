import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';
import '../../../core/state/auth_state.dart';
import '../services/ehall_order_cache_storage.dart';
import 'ehall_provider.dart';

/// 进行中办事工单缓存（首页“办事工单”数据源）。
/// 登录成功后自动静默拉取并缓存。
final ehallOrderCacheProvider = NotifierProvider<
    EhallOrderCacheNotifier, AsyncValue<List<EhallOrderItem>>>(
  EhallOrderCacheNotifier.new,
);

class EhallOrderCacheNotifier
    extends Notifier<AsyncValue<List<EhallOrderItem>>> {
  final _logger = Logger();
  bool _disposed = false;
  bool get mounted => !_disposed;

  @override
  AsyncValue<List<EhallOrderItem>> build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    Future.microtask(_init);

    // 仅监听认证布尔态变化，避免无关 AuthState 字段抖动触发刷新
    ref.listen<bool>(isAuthenticatedProvider, (previous, next) {
      if (previous != true && next) {
        _logger.i('🔐 Login success detected, auto-refreshing ehall orders...');
        _silentRefresh();
      } else if (!next) {
        clear();
      }
    });

    return const AsyncValue.loading();
  }

  Future<void> _init() async {
    final cached = await EhallOrderCacheStorage.getCachedItems();
    if (mounted) {
      state = AsyncValue.data(cached);
    }

    if (ref.read(isAuthenticatedProvider)) {
      _silentRefresh();
    }
  }

  Future<void> _silentRefresh() async {
    try {
      final gw = ref.read(ehallGatewayProvider);
      await gw.ensureSession();
      final page = await gw.fetchOrders(
        status: EhallOrderStatus.ongoing,
        pageSize: 30,
      );
      await EhallOrderCacheStorage.saveItems(page.data);
      if (mounted) state = AsyncValue.data(page.data);
    } catch (e) {
      _logger.w('⚠️ Silent refresh ehall orders failed: $e');
    }
  }

  Future<void> refresh() => _silentRefresh();

  Future<void> clear() async {
    await EhallOrderCacheStorage.clearItems();
    if (mounted) state = const AsyncValue.data([]);
  }
}
