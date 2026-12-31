import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/background_worker.dart';
import '../../../core/services/live_scheduler.dart';
import '../../../core/services/notification_service.dart';
import 'profile_hooks.dart';

/// 作业提醒模式
enum HomeworkReminderMode {
  followCourse('follow_course'),
  repeat('repeat'),
  once('once');

  const HomeworkReminderMode(this.storageValue);
  final String storageValue;

  static HomeworkReminderMode resolve({
    required String? storedMode,
    required bool legacyRepeatEnabled,
  }) {
    for (final mode in values) {
      if (mode.storageValue == storedMode) return mode;
    }
    return legacyRepeatEnabled ? repeat : followCourse;
  }
}

class SettingsState {
  final int reminderMinutes; // 0: 不通知, 5, 10, 20, 30, 40, 50, 60
  final double homeworkReminderHours; // 0: 不通知, 0.5, 1, 2, 6, 12, 24, 48
  final HomeworkReminderMode homeworkReminderMode; // 跟随上课 / 持续提醒 / 仅通知一次
  final bool homeworkRepeatEnabled; // 是否在完成前重复提醒（兼容旧版本字段）
  final int homeworkRepeatIntervalMinutes; // 重复提醒间隔（分钟，默认 60）
  final bool homeworkRemindAfterDue; // 截止后是否继续提醒（最多24小时）
  final int libraryReminderMinutes; // 0: 不通知, 5, 10, 20, 30, 40, 50, 60
  final bool courseLiveEnabled; // Android 16+ Live Updates 实时活动开关
  final bool flymeLiveEnabled; // Flyme 12+ 实况通知开关（与 courseLiveEnabled 互斥）
  final bool timetableAutoSyncEnabled; // 登录后自动同步课表总开关（默认开）
  final bool cloudBackupAutoSyncEnabled; // 本地更改后自动同步备份到云盘（默认关）
  final bool timetableSubscriptionEnabled; // 课表云端订阅自动上传开关（默认关）
  final String? timetableSubscriptionUuid; // 课表云端订阅 UUID（无则 null）
  final String? manualFirstWeekMondayIso; // 手动指定的本学期第一周周一（ISO 日期，无则 null）
  final bool timetableShowEndTime; // 周视图中显示下课时间（默认关）

  SettingsState({
    required this.reminderMinutes,
    required this.homeworkReminderHours,
    this.homeworkReminderMode = HomeworkReminderMode.followCourse,
    this.homeworkRepeatEnabled = false,
    this.homeworkRepeatIntervalMinutes = 60,
    this.homeworkRemindAfterDue = false,
    required this.libraryReminderMinutes,
    this.courseLiveEnabled = false,
    this.flymeLiveEnabled = false,
    this.timetableAutoSyncEnabled = true,
    this.cloudBackupAutoSyncEnabled = false,
    this.timetableSubscriptionEnabled = false,
    this.timetableSubscriptionUuid,
    this.manualFirstWeekMondayIso,
    this.timetableShowEndTime = false,
  });

  SettingsState copyWith({
    int? reminderMinutes,
    double? homeworkReminderHours,
    HomeworkReminderMode? homeworkReminderMode,
    bool? homeworkRepeatEnabled,
    int? homeworkRepeatIntervalMinutes,
    bool? homeworkRemindAfterDue,
    int? libraryReminderMinutes,
    bool? courseLiveEnabled,
    bool? flymeLiveEnabled,
    bool? timetableAutoSyncEnabled,
    bool? cloudBackupAutoSyncEnabled,
    bool? timetableSubscriptionEnabled,
    String? timetableSubscriptionUuid,
    String? manualFirstWeekMondayIso,
    bool? timetableShowEndTime,
  }) {
    return SettingsState(
      reminderMinutes: reminderMinutes ?? this.reminderMinutes,
      homeworkReminderHours:
          homeworkReminderHours ?? this.homeworkReminderHours,
      homeworkReminderMode: homeworkReminderMode ?? this.homeworkReminderMode,
      homeworkRepeatEnabled:
          homeworkRepeatEnabled ?? this.homeworkRepeatEnabled,
      homeworkRepeatIntervalMinutes:
          homeworkRepeatIntervalMinutes ?? this.homeworkRepeatIntervalMinutes,
      homeworkRemindAfterDue:
          homeworkRemindAfterDue ?? this.homeworkRemindAfterDue,
      libraryReminderMinutes:
          libraryReminderMinutes ?? this.libraryReminderMinutes,
      courseLiveEnabled: courseLiveEnabled ?? this.courseLiveEnabled,
      flymeLiveEnabled: flymeLiveEnabled ?? this.flymeLiveEnabled,
      timetableAutoSyncEnabled:
          timetableAutoSyncEnabled ?? this.timetableAutoSyncEnabled,
      cloudBackupAutoSyncEnabled:
          cloudBackupAutoSyncEnabled ?? this.cloudBackupAutoSyncEnabled,
      timetableSubscriptionEnabled:
          timetableSubscriptionEnabled ?? this.timetableSubscriptionEnabled,
      timetableSubscriptionUuid:
          timetableSubscriptionUuid ?? this.timetableSubscriptionUuid,
      manualFirstWeekMondayIso:
          manualFirstWeekMondayIso ?? this.manualFirstWeekMondayIso,
      timetableShowEndTime: timetableShowEndTime ?? this.timetableShowEndTime,
    );
  }
}

final settingsProvider =
    NotifierProvider<SettingsNotifier, SettingsState>(SettingsNotifier.new);

class SettingsNotifier extends Notifier<SettingsState> {
  // 多个 Provider 可能同时触发重排程（例如课表/作业/图书馆同步）。
  // 串行化 cancelAll + schedule，避免后一个调用在前一个调用排程期间把通知清空。
  Future<void>? _rescheduleInFlight;
  bool _rescheduleRequested = false;
  int _settingsRevision = 0;
  static const String _reminderKey = 'course_reminder_minutes';
  static const String _hwReminderKey = 'homework_reminder_hours';
  static const String _hwReminderModeKey = 'homework_reminder_mode';
  static const String _hwRepeatEnabledKey = 'homework_repeat_enabled';
  static const String _hwRepeatIntervalKey = 'homework_repeat_interval_minutes';
  static const String _hwRemindAfterDueKey = 'homework_remind_after_due';
  static const String _libraryReminderKey = 'library_reminder_minutes';
  static const String _courseLiveKey = 'course_live_enabled';
  static const String _flymeLiveKey = 'flyme_live_enabled';

  /// 课表自动同步开关的持久化 key（默认开）。
  /// auth 层的静默同步直接读 SharedPreferences，避免依赖 settings 加载时序。
  static const String timetableAutoSyncKey = 'timetable_auto_sync';

  /// 云备份自动同步开关的持久化 key（默认关）。
  static const String cloudBackupAutoSyncKey = 'cloud_backup_auto_sync';

  static const String _timetableSubEnabledKey = 'timetable_subscription_enabled';
  static const String _timetableSubUuidKey = 'timetable_subscription_uuid';

  /// 周视图中显示下课时间的持久化 key（默认关）。
  static const String timetableShowEndTimeKey = 'timetable_show_end_time';

  void _markCloudBackupDirty() => ref.read(profileCloudBackupMarkDirtyProvider)();

  @override
  SettingsState build() {
    Future.microtask(_loadSettings);
    return SettingsState(
      reminderMinutes: 0,
      homeworkReminderHours: 0,
      libraryReminderMinutes: 0,
    );
  }

  Future<void> _loadSettings() async {
    final revision = _settingsRevision;
    final prefs = await SharedPreferences.getInstance();
    final minutes = prefs.getInt(_reminderKey) ?? 0;
    final hwHours = prefs.getDouble(_hwReminderKey) ?? 0;
    final hwRepeatEnabled = prefs.getBool(_hwRepeatEnabledKey) ?? false;
    final hwMode = HomeworkReminderMode.resolve(
      storedMode: prefs.getString(_hwReminderModeKey),
      legacyRepeatEnabled: hwRepeatEnabled,
    );
    final hwRepeatInterval = prefs.getInt(_hwRepeatIntervalKey) ?? 60;
    final hwRemindAfterDue = prefs.getBool(_hwRemindAfterDueKey) ?? false;
    final libMinutes = prefs.getInt(_libraryReminderKey) ?? 0;
    final liveEnabled = prefs.getBool(_courseLiveKey) ?? false;
    final flymeEnabled = prefs.getBool(_flymeLiveKey) ?? false;
    final autoSyncEnabled = prefs.getBool(timetableAutoSyncKey) ?? true;
    final cloudBackupEnabled = prefs.getBool(cloudBackupAutoSyncKey) ?? false;
    final showEndTime = prefs.getBool(timetableShowEndTimeKey) ?? false;
    final subEnabled = prefs.getBool(_timetableSubEnabledKey) ?? false;
    final subUuid = prefs.getString(_timetableSubUuidKey);
    final manualMonday = await ref
        .read(profileTimetableStorageHookProvider)
        .readManualFirstWeekMonday();
    // 用户已在加载期间修改设置时，不能用旧快照覆盖新 state。
    if (revision != _settingsRevision) return;
    state = state.copyWith(
      reminderMinutes: minutes,
      homeworkReminderHours: hwHours,
      homeworkReminderMode: hwMode,
      homeworkRepeatEnabled: hwMode == HomeworkReminderMode.repeat,
      homeworkRepeatIntervalMinutes: hwRepeatInterval,
      homeworkRemindAfterDue: hwRemindAfterDue,
      libraryReminderMinutes: libMinutes,
      courseLiveEnabled: liveEnabled,
      flymeLiveEnabled: flymeEnabled,
      timetableAutoSyncEnabled: autoSyncEnabled,
      cloudBackupAutoSyncEnabled: cloudBackupEnabled,
      timetableSubscriptionEnabled: subEnabled,
      timetableSubscriptionUuid: subUuid,
      manualFirstWeekMondayIso: manualMonday?.toIso8601String(),
      timetableShowEndTime: showEndTime,
    );

    // 初始化时也尝试安排一次通知
    await rescheduleNotifications();
  }

  /// 备份导入后重新从持久化层加载并刷新通知排程。
  Future<void> reload() => _loadSettings();

  Future<void> setReminderMinutes(int minutes) async {
    _settingsRevision++;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_reminderKey, minutes);
    state = state.copyWith(reminderMinutes: minutes);

    // 更改设置后，立即重新安排通知
    await rescheduleNotifications();
    _markCloudBackupDirty();
  }

  Future<void> setHomeworkReminderHours(double hours) async {
    _settingsRevision++;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_hwReminderKey, hours);
    state = state.copyWith(homeworkReminderHours: hours);

    // 更改设置后，立即重新安排通知
    await rescheduleNotifications();
    _markCloudBackupDirty();
  }

  Future<void> setHomeworkReminderMode(HomeworkReminderMode mode) async {
    _settingsRevision++;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_hwReminderModeKey, mode.storageValue);
    final repeatEnabled = mode == HomeworkReminderMode.repeat;
    await prefs.setBool(_hwRepeatEnabledKey, repeatEnabled);
    state = state.copyWith(
      homeworkReminderMode: mode,
      homeworkRepeatEnabled: repeatEnabled,
    );

    await rescheduleNotifications();
    _markCloudBackupDirty();
  }

  Future<void> setHomeworkRepeatEnabled(bool enabled) async {
    await setHomeworkReminderMode(
      enabled ? HomeworkReminderMode.repeat : HomeworkReminderMode.once,
    );
  }

  Future<void> setHomeworkRepeatIntervalMinutes(int minutes) async {
    _settingsRevision++;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_hwRepeatIntervalKey, minutes);
    state = state.copyWith(homeworkRepeatIntervalMinutes: minutes);

    await rescheduleNotifications();
    _markCloudBackupDirty();
  }

  Future<void> setHomeworkRemindAfterDue(bool enabled) async {
    _settingsRevision++;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_hwRemindAfterDueKey, enabled);
    state = state.copyWith(homeworkRemindAfterDue: enabled);

    await rescheduleNotifications();
    _markCloudBackupDirty();
  }

  Future<void> setLibraryReminderMinutes(int minutes) async {
    _settingsRevision++;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_libraryReminderKey, minutes);
    state = state.copyWith(libraryReminderMinutes: minutes);

    // 更改设置后，立即重新安排通知
    await rescheduleNotifications();
    _markCloudBackupDirty();
  }

  /// Android 16+ Live Updates 实时活动总开关（仅做持久化，不触碰旧排程）。
  /// 开启时自动关闭互斥的 Flyme 实况通知。
  Future<void> setCourseLiveEnabled(bool enabled) async {
    _settingsRevision++;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_courseLiveKey, enabled);
    if (enabled) {
      await prefs.setBool(_flymeLiveKey, false);
      state = state.copyWith(courseLiveEnabled: true, flymeLiveEnabled: false);
    } else {
      state = state.copyWith(courseLiveEnabled: false);
    }
    // 传统通知静默/恢复 + 实时闹钟重编排都在 reschedule 里一并处理
    await rescheduleNotifications();
    _markCloudBackupDirty();
  }

  /// Flyme 12+ 实况通知总开关（仅做持久化）。
  /// 开启时自动关闭互斥的 AOSP 实时活动。
  Future<void> setFlymeLiveEnabled(bool enabled) async {
    _settingsRevision++;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_flymeLiveKey, enabled);
    if (enabled) {
      await prefs.setBool(_courseLiveKey, false);
      state = state.copyWith(flymeLiveEnabled: true, courseLiveEnabled: false);
    } else {
      state = state.copyWith(flymeLiveEnabled: false);
    }
    await rescheduleNotifications();
    _markCloudBackupDirty();
  }

  /// 课表自动同步总开关（默认开）。
  /// 关闭时删除本地课表（ICS/课程列表/原始课表），但保留调课/停课/加课规则
  /// 和元数据（开学周一）——无本地课表时规则（尤其是手动加课）仍能照常显示。
  /// 并重排通知以清除残留的课程提醒。用户之后可在课表页手动同步/加课。
  Future<void> setTimetableAutoSyncEnabled(bool enabled) async {
    _settingsRevision++;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(timetableAutoSyncKey, enabled);
    state = state.copyWith(timetableAutoSyncEnabled: enabled);

    if (!enabled) {
      await ref
          .read(profileTimetableStorageHookProvider)
          .clearTimetableOnAutoSyncDisabled();
      // 注意：保留 timetable_rules.json 和元数据（firstWeekMonday）
      await rescheduleNotifications();
    }
    _markCloudBackupDirty();
  }

  /// 手动指定本学期第一周周一（仅自动同步关闭时可在课表设置页修改）。
  /// 先写持久化再更新 state，保证监听者重载时能读到新值。
  Future<void> setManualFirstWeekMonday(DateTime monday) async {
    _settingsRevision++;
    final hook = ref.read(profileTimetableStorageHookProvider);
    await hook.saveManualFirstWeekMonday(monday);
    final saved = await hook.readManualFirstWeekMonday();
    state = state.copyWith(
      manualFirstWeekMondayIso: saved?.toIso8601String(),
    );
    _markCloudBackupDirty();
  }

  /// 设置是否在周视图中显示下课时间（默认关）。
  Future<void> setTimetableShowEndTime(bool value) async {
    _settingsRevision++;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(timetableShowEndTimeKey, value);
    state = state.copyWith(timetableShowEndTime: value);
    _markCloudBackupDirty();
  }

  /// 云备份自动同步总开关（默认关）。
  /// 打开后先拉云端最新覆盖本地，云上没有才推本地上去；
  /// 之后本地数据变更经 markDirty 去抖同步。
  /// 返回首次同步结果，调用方在 pulled 时刷新 Provider。
  Future<CloudSyncResult?> setCloudBackupAutoSyncEnabled(bool enabled) async {
    _settingsRevision++;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(cloudBackupAutoSyncKey, enabled);
    state = state.copyWith(cloudBackupAutoSyncEnabled: enabled);

    if (enabled) {
      return ref.read(profileCloudBackupInitialSyncProvider)();
    }
    return null;
  }

  Future<int> getPendingNotificationCount() {
    return ref.read(notificationServiceProvider).getPendingCount();
  }

  /// 判断是否需要补排通知（距上次重排程超过 12 小时或系统中已无待处理通知）。
  Future<bool> needsNotificationReschedule() async {
    final prefs = await SharedPreferences.getInstance();
    final lastTs = prefs.getInt('last_notification_reschedule_ts') ?? 0;
    final last = DateTime.fromMillisecondsSinceEpoch(lastTs);
    final pendingCount = await getPendingNotificationCount();
    return DateTime.now().difference(last).inHours >= 12 || pendingCount == 0;
  }

  Future<void> rescheduleNotifications() {
    // 多个数据源可能在同一时间请求重排程。合并请求，避免重复执行
    // cancelAll -> schedule，减少日志中的重复清空，也缩短通知缺口窗口。
    _rescheduleRequested = true;
    return _rescheduleInFlight ??= _runRescheduleLoop().whenComplete(() {
      _rescheduleInFlight = null;
    });
  }

  Future<void> _runRescheduleLoop() async {
    do {
      _rescheduleRequested = false;
      try {
        await _doRescheduleNotifications();
      } catch (e) {
        debugPrint('⚠️ 重排通知发生未捕获异常: $e');
      }
    } while (_rescheduleRequested);
  }

  Future<void> _doRescheduleNotifications() async {
    final notificationService = ref.read(notificationServiceProvider);

    // 0. 先取消所有旧通知，防止重复或残留
    try {
      await notificationService.cancelAll();
    } catch (e) {
      debugPrint('⚠️ 取消旧通知失败: $e');
    }

    // 1-3. 由各业务 feature 注册的通知重排程钩子（课程、考试、作业、图书馆）
    final hooks = ref.read(profileNotificationRescheduleHooksProvider);
    for (final hook in hooks) {
      try {
        await hook(notificationService, state);
      } catch (e) {
        debugPrint('⚠️ 执行通知重排程钩子失败: $e');
      }
    }

    // 4. 同步后台周期任务注册状态（BackgroundWorker 内部已合并/节流，避免启动期重复注册）
    try {
      await BackgroundWorker.ensurePeriodicReschedule();
    } catch (_) {}

    // 5. 实时卡闹钟全量重编排（关开关时会清闹钟+撤残留卡）
    try {
      await ref.read(liveSchedulerProvider).sync();
    } catch (_) {}

    // 只有整批排程走完后才更新时间戳。若中途失败，App 恢复时会再次补排。
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        'last_notification_reschedule_ts',
        DateTime.now().millisecondsSinceEpoch,
      );
    } catch (_) {}
  }

  Future<void> setTimetableSubscriptionEnabled(bool enabled) async {
    _settingsRevision++;
    final hook = ref.read(profileTimetableSubscriptionHookProvider);
    await hook.setEnabled(enabled);
    final uuid = await hook.getUuid();
    state = state.copyWith(
      timetableSubscriptionEnabled: enabled,
      timetableSubscriptionUuid: uuid,
    );
  }

  Future<String> resetTimetableSubscriptionUuid() async {
    _settingsRevision++;
    final newUuid =
        await ref.read(profileTimetableSubscriptionHookProvider).resetUuid();
    state = state.copyWith(timetableSubscriptionUuid: newUuid);
    return newUuid;
  }
}
