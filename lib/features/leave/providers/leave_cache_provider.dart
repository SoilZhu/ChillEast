import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';
import '../../../core/state/auth_state.dart';
import '../services/leave_service.dart';
import '../services/leave_storage.dart';

/// 请假记录缓存（首页“请假申请”数据源）
/// 登录成功后自动静默拉取并缓存；首页只展示其中进行中的。
final leaveCacheProvider =
    NotifierProvider<LeaveCacheNotifier, AsyncValue<List<LeaveRecord>>>(
  LeaveCacheNotifier.new,
);

class LeaveCacheNotifier extends Notifier<AsyncValue<List<LeaveRecord>>> {
  final _logger = Logger();
  bool _disposed = false;
  bool get mounted => !_disposed;

  @override
  AsyncValue<List<LeaveRecord>> build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    Future.microtask(_init);

    // 仅监听认证布尔态变化，避免无关 AuthState 字段抖动触发刷新
    ref.listen<bool>(isAuthenticatedProvider, (previous, next) {
      if (previous != true && next) {
        _logger.i('🔐 Login success detected, auto-refreshing leaves...');
        _silentRefresh();
      }
    });

    return const AsyncValue.loading();
  }

  Future<void> _init() async {
    final cached = await LeaveStorage.getCachedItems();
    if (mounted) state = AsyncValue.data(cached);

    if (ref.read(isAuthenticatedProvider)) {
      _silentRefresh();
    }
  }

  Future<void> _silentRefresh() async {
    try {
      final items = await ref.read(leaveServiceProvider).fetchList();
      await LeaveStorage.saveItems(items);
      if (mounted) state = AsyncValue.data(items);
    } catch (e) {
      _logger.w('⚠️ Silent refresh leaves failed: $e');
    }
  }

  Future<void> refresh() => _silentRefresh();

  Future<void> clear() async {
    await LeaveStorage.clearItems();
    if (mounted) state = const AsyncValue.data([]);
  }
}
