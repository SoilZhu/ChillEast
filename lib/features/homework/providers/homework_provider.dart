import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/contracts/backup_contracts.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/services/notification_service.dart';
import '../services/homework_notification_scheduler.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../services/homework_service.dart';
import '../services/homework_storage.dart';

export '../services/homework_service.dart' show homeworkServiceProvider;

/// Overridable hook to trigger global notification rescheduling without
/// importing `features/profile`.
final homeworkRescheduleNotificationsProvider =
    Provider<Future<void> Function()?>((ref) => null);

final homeworkStorageProvider = Provider(
  (ref) => HomeworkStorage(
    onDirty: () => ref.read(backupDirtyNotifierProvider).markDirty(),
  ),
);

/// 作业列表提供者
final homeworkProvider =
    NotifierProvider<HomeworkNotifier, AsyncValue<List<HomeworkModel>>>(
  HomeworkNotifier.new,
);

class HomeworkNotifier extends Notifier<AsyncValue<List<HomeworkModel>>> {
  final _logger = Logger();
  Ref get _ref => ref;

  @override
  AsyncValue<List<HomeworkModel>> build() {
    _init();

    // 仅监听认证布尔态变化，避免无关 AuthState 字段抖动触发刷新
    ref.listen<bool>(isAuthenticatedProvider, (previous, next) {
      if (previous != true && next) {
        final username = ref.read(authStateProvider).username;
        if (username != null) {
          _logger.i('🔐 Login success detected, auto-refreshing homework...');
          _silentRefresh(username);
        }
      }
    });

    return const AsyncValue.loading();
  }

  Future<void> _init() async {
    final storage = _ref.read(homeworkStorageProvider);
    final local = await storage.readHomeworkList();
    
    if (local.isNotEmpty) {
      state = AsyncValue.data(local);
      // 读完本地后，触发一次通知安排（补偿）
      _scheduleReminders(local);
    }

    if (ref.read(isAuthenticatedProvider)) {
      final username = ref.read(authStateProvider).username;
      if (username != null) {
        // 如果已登录，在读完本地后静默刷一下（无感）
        _silentRefresh(username);
      } else if (local.isEmpty) {
        state = const AsyncValue.data([]);
      }
    } else {
      if (local.isEmpty) {
        state = const AsyncValue.data([]);
      }
    }
  }

  /// 无感刷新
  Future<void> _silentRefresh(String studentId) async {
    try {
      final scraped = await _ref.read(homeworkServiceProvider).fetchHomeworkList(studentId);
      final manual = await _collectManualUnion();
      
      final merged = [...manual, ...scraped];
      await _ref.read(homeworkStorageProvider).saveHomeworkList(merged);
      state = AsyncValue.data(merged);
      _scheduleReminders(merged);
    } catch (e) {
      _logger.w('⚠️ Silent refresh homework failed: $e');
    }
  }

  /// 手动刷新 (显示 loading)
  Future<void> refresh(String studentId) async {
    try {
      state = const AsyncValue<List<HomeworkModel>>.loading().copyWithPrevious(state);
      final scraped = await _ref.read(homeworkServiceProvider).fetchHomeworkList(studentId);
      
      final manual = await _collectManualUnion();
      final merged = [...manual, ...scraped];
      await _ref.read(homeworkStorageProvider).saveHomeworkList(merged);
      state = AsyncValue.data(merged);
      _scheduleReminders(merged);
    } catch (e, st) {
      _logger.e('❌ Refresh homework failed: $e');
      final prev = state.valueOrNull != null ? AsyncValue.data(state.valueOrNull!) : state;
      state = AsyncValue<List<HomeworkModel>>.error(e, st).copyWithPrevious(prev);
    }
  }

  /// 退出登录时清除 (仅清除爬取的，保留手动的)
  Future<void> clearAll() async {
    final manual = await _collectManualUnion();
    await _ref.read(homeworkStorageProvider).saveHomeworkList(manual);
    state = AsyncValue.data(manual);
    _rescheduleAll();
  }

  /// 添加手动作业
  Future<void> addManualHomework({
    required String title,
    String courseName = '',
    DateTime? endTime,
    String remarks = '',
  }) async {
    final newItem = HomeworkModel(
      id: 'manual_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      courseName: courseName,
      endTime: endTime,
      status: HomeworkStatus.pending,
      studentId: 'manual',
      isManual: true,
      createdAt: DateTime.now(),
      remarks: remarks,
    );

    final current = state.valueOrNull ?? [];
    final updated = [newItem, ...current];
    state = AsyncValue.data(updated);
    await _ref.read(homeworkStorageProvider).saveHomeworkList(updated);
    _scheduleReminders(updated);
  }

  /// 删除作业
  Future<void> deleteHomework(String id) async {
    final current = state.valueOrNull ?? [];
    final updated = current.where((e) => e.id != id).toList();
    // 先同步更新内存中的 state，确保 Dismissible 回调后组件树立即移除该项
    state = AsyncValue.data(updated);
    await _ref.read(homeworkStorageProvider).saveHomeworkList(updated);
    // 取消幽灵闹钟：删除后重调度
    _rescheduleAll();
  }

  /// 切换完成状态
  Future<void> toggleStatus(String id) async {
    final current = state.valueOrNull ?? [];
    final updated = current.map((e) {
      if (e.id == id) {
        final newStatus = e.status == HomeworkStatus.completed 
            ? HomeworkStatus.pending 
            : HomeworkStatus.completed;
        return e.copyWith(status: newStatus);
      }
      return e;
    }).toList();
    state = AsyncValue.data(updated);
    await _ref.read(homeworkStorageProvider).saveHomeworkList(updated);
    _rescheduleAll();
  }

  /// 存档/撤销存档
  Future<void> setArchived(String id, bool archived) async {
    final current = state.valueOrNull ?? [];
    final updated = current.map((e) {
      if (e.id == id) {
        return e.copyWith(status: archived ? HomeworkStatus.archived : HomeworkStatus.pending);
      }
      return e;
    }).toList();
    state = AsyncValue.data(updated);
    await _ref.read(homeworkStorageProvider).saveHomeworkList(updated);
    _rescheduleAll();
  }

  /// 撤销删除 (恢复之前的状态)
  Future<void> restoreList(List<HomeworkModel> oldList) async {
    await _ref.read(homeworkStorageProvider).saveHomeworkList(oldList);
    state = AsyncValue.data(oldList);
    _rescheduleAll();
  }

  /// Agent/MCP 工具直接写 HomeworkStorage 后调用，
  /// 把文件最新内容重新载入到内存 state，保证作业页立刻可见。
  Future<void> reloadFromStorage() async {
    try {
      final list = await _ref.read(homeworkStorageProvider).readHomeworkList();
      state = AsyncValue.data(list);
      _scheduleReminders(list);
    } catch (e) {
      _logger.w('⚠️ Reload homework from storage failed: $e');
    }
  }

  /// 合并内存 state 与文件中的手动作业（以文件为准 + 保留仅存在于内存的），
  /// 避免 Agent 添加后被 refresh/_silentRefresh 用旧 state 覆盖丢失。
  Future<List<HomeworkModel>> _collectManualUnion() async {
    final fromState =
        (state.valueOrNull ?? []).where((e) => e.isManual).toList();
    List<HomeworkModel> fromStorage = [];
    try {
      fromStorage = (await _ref
              .read(homeworkStorageProvider)
              .readHomeworkList())
          .where((e) => e.isManual)
          .toList();
    } catch (_) {}
    final storageIds = fromStorage.map((e) => e.id).toSet();
    final stateOnly =
        fromState.where((e) => !storageIds.contains(e.id)).toList();
    return [...fromStorage, ...stateOnly];
  }

  void _rescheduleAll() {
    // 统一走全局重调度，避免幽灵闹钟残留
    try {
      final reschedule = _ref.read(homeworkRescheduleNotificationsProvider);
      if (reschedule != null) {
        reschedule();
      } else {
        _scheduleReminders(state.valueOrNull ?? []);
      }
    } catch (e) {
      _logger.w('⚠️ reschedule after homework change failed: $e');
      // 降级：至少重调度当前作业列表
      _scheduleReminders(state.valueOrNull ?? []);
    }
  }

  Future<void> _scheduleReminders(List<HomeworkModel> list) async {
    if (list.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final hours = prefs.getDouble('homework_reminder_hours') ?? 0;
    if (hours <= 0) return;
    final liveOn = (prefs.getBool('course_live_enabled') ?? false) ||
        (prefs.getBool('flyme_live_enabled') ?? false);
    final repeatEnabled = prefs.getBool('homework_repeat_enabled') ?? false;
    final storedMode = prefs.getString('homework_reminder_mode');
    final mode = (storedMode == 'follow_course' ||
            storedMode == 'repeat' ||
            storedMode == 'once')
        ? storedMode!
        : (repeatEnabled ? 'repeat' : 'follow_course');
    if (mode == 'follow_course' && liveOn) return;

    final isRepeat = mode == 'repeat';
    final repeatIntervalMinutes =
        prefs.getInt('homework_repeat_interval_minutes') ?? 60;
    final remindAfterDue = prefs.getBool('homework_remind_after_due') ?? false;
    _ref.read(notificationServiceProvider).scheduleHomeworkReminders(
          list,
          hours,
          repeatEnabled: isRepeat,
          repeatIntervalMinutes: repeatIntervalMinutes,
          remindAfterDue: isRepeat ? remindAfterDue : false,
          useCourseChannel: mode == 'follow_course',
        );
  }
}
