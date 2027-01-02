import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/services/home_widget_service.dart';
import '../../../../core/state/auth_state.dart';
import '../../../../core/utils/app_logger.dart';
import '../services/campus_card_service.dart';

/// 校园卡信息与余额缓存（首页“校园卡余额”数据源）
final campusCardCacheProvider =
    NotifierProvider<CampusCardCacheNotifier, AsyncValue<CampusCardInfo?>>(
  CampusCardCacheNotifier.new,
);

class CampusCardCacheNotifier extends Notifier<AsyncValue<CampusCardInfo?>> {
  final _logger = AppLogger.instance;
  bool _disposed = false;
  bool get mounted => !_disposed;

  @override
  AsyncValue<CampusCardInfo?> build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    Future.microtask(_init);

    // 仅监听认证布尔态变化，避免无关 AuthState 字段抖动触发刷新
    ref.listen<bool>(isAuthenticatedProvider, (previous, next) {
      if (previous != true && next) {
        _logger.i('🔐 Login success detected, auto-refreshing campus card...');
        _silentRefresh();
      }
    });

    return const AsyncValue.loading();
  }

  Future<void> _init() async {
    final service = ref.read(campusCardServiceProvider);
    final cached = await service.getStoredCardInfo();
    if (mounted) {
      state = AsyncValue.data(cached);
      _syncWidget(cached);
    }

    if (ref.read(isAuthenticatedProvider)) {
      _silentRefresh();
    }
  }

  Future<void> _silentRefresh() async {
    try {
      final info =
          await ref.read(campusCardServiceProvider).fetchRechargeInfo();
      if (mounted) {
        state = AsyncValue.data(info);
        _syncWidget(info);
      }
    } catch (e) {
      _logger.w('⚠️ Silent refresh campus card info failed: $e');
    }
  }

  Future<void> refresh() => _silentRefresh();

  void update(CampusCardInfo info) {
    if (mounted) {
      state = AsyncValue.data(info);
      _syncWidget(info);
    }
  }

  void clear() {
    if (mounted) {
      state = const AsyncValue.data(null);
      _syncWidget(null);
    }
  }

  void _syncWidget(CampusCardInfo? info) {
    HomeWidgetService().updateCardBalanceCache(
      name: info?.name,
      idserial: info?.idserial,
      balance: info?.balance,
      hasInfo: info != null,
    );
  }
}
