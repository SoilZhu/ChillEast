import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';
import '../../../core/state/auth_state.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../services/repair_service.dart';
import '../services/repair_cache_storage.dart';

/// 处理中报修工单缓存（首页“报修工单”数据源）
/// 登录成功后自动静默拉取并缓存。
final repairCacheProvider =
    NotifierProvider<RepairCacheNotifier, AsyncValue<List<RepairOrder>>>(
  RepairCacheNotifier.new,
);

class RepairCacheNotifier extends Notifier<AsyncValue<List<RepairOrder>>> {
  final _logger = Logger();
  bool _disposed = false;
  bool get mounted => !_disposed;

  @override
  AsyncValue<List<RepairOrder>> build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    Future.microtask(_init);

    // 仅监听认证布尔态变化，避免无关 AuthState 字段抖动触发刷新
    ref.listen<bool>(isAuthenticatedProvider, (previous, next) {
      if (previous != true && next) {
        _logger.i('🔐 Login success detected, auto-refreshing repairs...');
        ref.read(repairServiceProvider).invalidateSession();
        _silentRefresh();
      } else if (!next) {
        ref.read(repairServiceProvider).invalidateSession();
        clear();
      }
    });

    return const AsyncValue.loading();
  }

  Future<void> _init() async {
    final raws = await RepairCacheStorage.getCachedRaws();
    if (mounted) {
      state = AsyncValue.data(
        raws.map((raw) {
          try {
            return RepairOrder.fromJson(raw);
          } catch (_) {
            return null;
          }
        }).whereType<RepairOrder>().toList(),
      );
    }

    if (ref.read(isAuthenticatedProvider)) {
      _silentRefresh();
    }
  }

  Future<void> _silentRefresh() async {
    try {
      final items =
          await ref.read(repairServiceProvider).fetchOrders(ongoing: true);
      await RepairCacheStorage.saveRaws(items.map((e) => e.raw).toList());
      if (mounted) state = AsyncValue.data(items);
    } catch (e) {
      _logger.w('⚠️ Silent refresh repairs failed: $e');
    }
  }

  Future<void> refresh() => _silentRefresh();

  Future<void> clear() async {
    await RepairCacheStorage.clearItems();
    if (mounted) state = const AsyncValue.data([]);
  }
}
