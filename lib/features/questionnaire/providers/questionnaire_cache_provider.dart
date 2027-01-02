import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';
import '../../../core/state/auth_state.dart';
import '../services/questionnaire_service.dart';
import '../services/questionnaire_storage.dart';

/// 学工问卷列表缓存（首页“待完成的问卷”数据源）
/// 登录成功后自动静默拉取并缓存；首页只展示其中待填写的。
final questionnaireCacheProvider = NotifierProvider<
    QuestionnaireCacheNotifier, AsyncValue<List<QuestionnaireItem>>>(
  QuestionnaireCacheNotifier.new,
);

class QuestionnaireCacheNotifier
    extends Notifier<AsyncValue<List<QuestionnaireItem>>> {
  final _logger = Logger();
  bool _disposed = false;
  bool get mounted => !_disposed;

  @override
  AsyncValue<List<QuestionnaireItem>> build() {
    _disposed = false;
    ref.onDispose(() => _disposed = true);
    Future.microtask(_init);

    // 仅监听认证布尔态变化，避免无关 AuthState 字段抖动触发刷新
    ref.listen<bool>(isAuthenticatedProvider, (previous, next) {
      if (previous != true && next) {
        _logger.i('🔐 Login success detected, auto-refreshing questionnaires...');
        _silentRefresh();
      }
    });

    return const AsyncValue.loading();
  }

  Future<void> _init() async {
    final cached = await QuestionnaireStorage.getCachedItems();
    if (mounted) state = AsyncValue.data(cached);

    if (ref.read(isAuthenticatedProvider)) {
      // 已登录时读完缓存再静默刷一下（无感）
      _silentRefresh();
    }
  }

  /// 无感刷新（登录后自动调用，失败静默保留缓存）
  Future<void> _silentRefresh() async {
    try {
      final items = await ref.read(questionnaireServiceProvider).fetchList();
      await QuestionnaireStorage.saveItems(items);
      if (mounted) state = AsyncValue.data(items);
    } catch (e) {
      _logger.w('⚠️ Silent refresh questionnaires failed: $e');
    }
  }

  /// 手动刷新（提交问卷回来后调用）
  Future<void> refresh() => _silentRefresh();

  /// 退出登录时清空
  Future<void> clear() async {
    await QuestionnaireStorage.clearItems();
    if (mounted) state = const AsyncValue.data([]);
  }
}
