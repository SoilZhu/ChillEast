import 'dart:async';
import '../../../core/platform/platform_info.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/services/analytics_service.dart';
import '../../../core/services/course_live_service.dart';
import '../../../core/services/flyme_live_service.dart';
import '../../../core/services/notification_service.dart';
import '../services/cloud_backup_manager.dart';

/// 供引导向导读取的初始设置快照（与 profile 解耦）。
class CloudSyncInitialSettings {
  final int reminderMinutes;
  final double homeworkReminderHours;
  final int libraryReminderMinutes;
  final bool courseLiveEnabled;
  final bool flymeLiveEnabled;

  const CloudSyncInitialSettings({
    this.reminderMinutes = 0,
    this.homeworkReminderHours = 0,
    this.libraryReminderMinutes = 0,
    this.courseLiveEnabled = false,
    this.flymeLiveEnabled = false,
  });
}

/// 引导向导与 profile 设置/刷新之间的解耦钩子（由 app 层 override 注入）。
class CloudSyncSettingsHook {
  final CloudSyncInitialSettings Function()? _readInitialSettings;
  final Future<({bool pulled, Map<String, dynamic>? backup})?> Function()?
      _enableCloudBackupAutoSync;
  final Future<void> Function()? _enableTimetableAutoSync;
  final Future<void> Function(int minutes)? _setCourseReminderMinutes;
  final Future<void> Function(bool enabled)? _setCourseLiveEnabled;
  final Future<void> Function(bool enabled)? _setFlymeLiveEnabled;
  final Future<void> Function(double hours)? _setHomeworkReminderHours;
  final Future<void> Function(int minutes)? _setLibraryReminderMinutes;
  final Future<void> Function()? _enableTimetableSubscription;
  final Future<void> Function(Ref ref, Map<String, dynamic> backup)?
      _refreshAfterRestore;

  const CloudSyncSettingsHook({
    CloudSyncInitialSettings Function()? readInitialSettings,
    Future<({bool pulled, Map<String, dynamic>? backup})?> Function()?
        enableCloudBackupAutoSync,
    Future<void> Function()? enableTimetableAutoSync,
    Future<void> Function(int minutes)? setCourseReminderMinutes,
    Future<void> Function(bool enabled)? setCourseLiveEnabled,
    Future<void> Function(bool enabled)? setFlymeLiveEnabled,
    Future<void> Function(double hours)? setHomeworkReminderHours,
    Future<void> Function(int minutes)? setLibraryReminderMinutes,
    Future<void> Function()? enableTimetableSubscription,
    Future<void> Function(Ref ref, Map<String, dynamic> backup)?
        refreshAfterRestore,
  })  : _readInitialSettings = readInitialSettings,
        _enableCloudBackupAutoSync = enableCloudBackupAutoSync,
        _enableTimetableAutoSync = enableTimetableAutoSync,
        _setCourseReminderMinutes = setCourseReminderMinutes,
        _setCourseLiveEnabled = setCourseLiveEnabled,
        _setFlymeLiveEnabled = setFlymeLiveEnabled,
        _setHomeworkReminderHours = setHomeworkReminderHours,
        _setLibraryReminderMinutes = setLibraryReminderMinutes,
        _enableTimetableSubscription = enableTimetableSubscription,
        _refreshAfterRestore = refreshAfterRestore;

  CloudSyncInitialSettings readInitialSettings() =>
      _readInitialSettings?.call() ?? const CloudSyncInitialSettings();

  Future<({bool pulled, Map<String, dynamic>? backup})?>
      enableCloudBackupAutoSync() async => _enableCloudBackupAutoSync?.call();

  Future<void> enableTimetableAutoSync() async =>
      _enableTimetableAutoSync?.call();

  Future<void> setCourseReminderMinutes(int minutes) async =>
      _setCourseReminderMinutes?.call(minutes);

  Future<void> setCourseLiveEnabled(bool enabled) async =>
      _setCourseLiveEnabled?.call(enabled);

  Future<void> setFlymeLiveEnabled(bool enabled) async =>
      _setFlymeLiveEnabled?.call(enabled);

  Future<void> setHomeworkReminderHours(double hours) async =>
      _setHomeworkReminderHours?.call(hours);

  Future<void> setLibraryReminderMinutes(int minutes) async =>
      _setLibraryReminderMinutes?.call(minutes);

  Future<void> enableTimetableSubscription() async =>
      _enableTimetableSubscription?.call();

  Future<void> refreshAfterRestore(
    Ref ref,
    Map<String, dynamic> backup,
  ) async =>
      _refreshAfterRestore?.call(ref, backup);
}

final cloudSyncSettingsHookProvider = Provider<CloudSyncSettingsHook>(
  (ref) => const CloudSyncSettingsHook(),
);

class CloudSyncPromptPendingNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setPending(bool value) => state = value;
}

/// 登录后是否展示同步推荐页（仅手动登录成功时置 true，内存态）。
final cloudSyncPromptPendingProvider =
    NotifierProvider<CloudSyncPromptPendingNotifier, bool>(
  CloudSyncPromptPendingNotifier.new,
);

class CloudSyncPromptState {
  final int currentPage;
  final bool busy;
  final int selectedCourseMinutes;
  final double selectedHwHours;
  final int selectedLibMinutes;
  final bool liveSupported;
  final bool isFlyme;
  final bool useLiveActivity;
  final bool analyticsEnabled;

  const CloudSyncPromptState({
    this.currentPage = 0,
    this.busy = false,
    this.selectedCourseMinutes = 30,
    this.selectedHwHours = 48.0,
    this.selectedLibMinutes = 30,
    this.liveSupported = false,
    this.isFlyme = false,
    this.useLiveActivity = true,
    this.analyticsEnabled = false,
  });

  CloudSyncPromptState copyWith({
    int? currentPage,
    bool? busy,
    int? selectedCourseMinutes,
    double? selectedHwHours,
    int? selectedLibMinutes,
    bool? liveSupported,
    bool? isFlyme,
    bool? useLiveActivity,
    bool? analyticsEnabled,
  }) {
    return CloudSyncPromptState(
      currentPage: currentPage ?? this.currentPage,
      busy: busy ?? this.busy,
      selectedCourseMinutes:
          selectedCourseMinutes ?? this.selectedCourseMinutes,
      selectedHwHours: selectedHwHours ?? this.selectedHwHours,
      selectedLibMinutes: selectedLibMinutes ?? this.selectedLibMinutes,
      liveSupported: liveSupported ?? this.liveSupported,
      isFlyme: isFlyme ?? this.isFlyme,
      useLiveActivity: useLiveActivity ?? this.useLiveActivity,
      analyticsEnabled: analyticsEnabled ?? this.analyticsEnabled,
    );
  }
}

final cloudSyncPromptControllerProvider = NotifierProvider.autoDispose<
    CloudSyncPromptController, CloudSyncPromptState>(
  CloudSyncPromptController.new,
);

class CloudSyncPromptController
    extends AutoDisposeNotifier<CloudSyncPromptState> {
  static const int currentGuideVersion = 3;
  static const String lastSeenGuideVersionKey =
      'last_seen_onboarding_guide_version';

  @override
  CloudSyncPromptState build() {
    final initial = _loadInitialState();
    Future.microtask(_loadAsyncFlags);
    return initial;
  }

  CloudSyncPromptState _loadInitialState() {
    var courseMinutes = 30;
    var hwHours = 48.0;
    var libMinutes = 30;
    var useLive = true;

    try {
      final settings =
          ref.read(cloudSyncSettingsHookProvider).readInitialSettings();
      const courseOptions = [5, 10, 20, 30, 40, 50, 60];
      if (courseOptions.contains(settings.reminderMinutes)) {
        courseMinutes = settings.reminderMinutes;
      }
      const hwOptions = [0.5, 1.0, 2.0, 6.0, 12.0, 24.0, 48.0];
      if (hwOptions.contains(settings.homeworkReminderHours)) {
        hwHours = settings.homeworkReminderHours;
      }
      const libOptions = [5, 10, 15, 20, 30, 60];
      if (libOptions.contains(settings.libraryReminderMinutes)) {
        libMinutes = settings.libraryReminderMinutes;
      }
      if (settings.courseLiveEnabled || settings.flymeLiveEnabled) {
        useLive = true;
      } else if (settings.reminderMinutes > 0) {
        useLive = false;
      }
    } catch (e) {
      debugPrint('⚠️ 加载已有配置失败: $e');
    }

    return CloudSyncPromptState(
      selectedCourseMinutes: courseMinutes,
      selectedHwHours: hwHours,
      selectedLibMinutes: libMinutes,
      useLiveActivity: useLive,
    );
  }

  Future<void> _loadAsyncFlags() async {
    try {
      final isAosp = await ref.read(courseLiveServiceProvider).isSupported();
      final isFlyme = await ref.read(flymeLiveServiceProvider).isSupported();
      final analytics = await AnalyticsService.isEnabled();
      state = state.copyWith(
        liveSupported: isAosp || isFlyme,
        isFlyme: isFlyme,
        analyticsEnabled: analytics,
      );
    } catch (_) {}
  }

  void setCurrentPage(int index) {
    state = state.copyWith(currentPage: index);
  }

  void setSelectedCourseMinutes(int minutes) {
    state = state.copyWith(selectedCourseMinutes: minutes);
  }

  void setSelectedHwHours(double hours) {
    state = state.copyWith(selectedHwHours: hours);
  }

  void setSelectedLibMinutes(int minutes) {
    state = state.copyWith(selectedLibMinutes: minutes);
  }

  void setUseLiveActivity(bool enabled) {
    state = state.copyWith(useLiveActivity: enabled);
  }

  void setAnalyticsEnabled(bool enabled) {
    state = state.copyWith(analyticsEnabled: enabled);
    AnalyticsService.setEnabled(enabled);
  }

  Future<void> handleStepAnalytics(bool enabled) async {
    state = state.copyWith(analyticsEnabled: enabled);
    await AnalyticsService.setEnabled(enabled);
    if (enabled) {
      await AnalyticsService.grantPrivacyConsent();
      unawaited(AnalyticsService.ping());
    }
  }

  Future<void> recordGuideSeen() async {
    try {
      await ref.read(cloudBackupManagerProvider).markOnboardingGuideSeen(
        versionKey: lastSeenGuideVersionKey,
        version: currentGuideVersion,
      );
    } catch (_) {}
    ref.read(cloudSyncPromptPendingProvider.notifier).setPending(false);
  }

  Future<void> _requestNotificationPermissionIfNeeded() async {
    try {
      if (AppPlatform.isIOS) {
        final status = await Permission.notification.status;
        if (!status.isGranted) {
          await Permission.notification.request();
        }
        return;
      }

      if (AppPlatform.isAndroid) {
        final notificationService = ref.read(notificationServiceProvider);
        final notifEnabled =
            await notificationService.areNotificationsEnabled();
        if (notifEnabled != true) {
          await notificationService.requestNotificationsPermission();
        }

        final canExact = await notificationService.canScheduleExactAlarms();
        if (canExact != true) {
          await notificationService.requestExactAlarmsPermission();
        }
      }
    } catch (e) {
      debugPrint('⚠️ 请求通知权限异常: $e');
    }
  }

  Future<void> handleStepCloudSync(bool enable) async {
    if (state.busy || !enable) return;
    state = state.copyWith(busy: true);
    try {
      final hook = ref.read(cloudSyncSettingsHookProvider);
      final result = await hook.enableCloudBackupAutoSync();
      if (result != null && result.pulled && result.backup != null) {
        await hook.refreshAfterRestore(ref, result.backup!);
      }
    } catch (e) {
      debugPrint('⚠️ 云备份初始化同步失败: $e');
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> handleStepTimetableSync(bool enable) async {
    if (state.busy || !enable) return;
    state = state.copyWith(busy: true);
    try {
      await ref.read(cloudSyncSettingsHookProvider).enableTimetableAutoSync();
    } catch (e) {
      debugPrint('⚠️ 课表自动同步开关设置失败: $e');
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> handleStepCourseReminder(bool enable) async {
    if (state.busy || !enable) return;
    state = state.copyWith(busy: true);
    try {
      await _requestNotificationPermissionIfNeeded();
      final hook = ref.read(cloudSyncSettingsHookProvider);
      await hook.setCourseReminderMinutes(state.selectedCourseMinutes);
      if (state.liveSupported && state.useLiveActivity) {
        if (state.isFlyme) {
          await hook.setFlymeLiveEnabled(true);
        } else {
          await hook.setCourseLiveEnabled(true);
        }
      }
    } catch (e) {
      debugPrint('⚠️ 上课提醒设置失败: $e');
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> handleStepHomeworkReminder(bool enable) async {
    if (state.busy || !enable) return;
    state = state.copyWith(busy: true);
    try {
      await _requestNotificationPermissionIfNeeded();
      await ref
          .read(cloudSyncSettingsHookProvider)
          .setHomeworkReminderHours(state.selectedHwHours);
    } catch (e) {
      debugPrint('⚠️ 作业提醒设置失败: $e');
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> handleStepLibraryReminder(bool enable) async {
    if (state.busy || !enable) return;
    state = state.copyWith(busy: true);
    try {
      await _requestNotificationPermissionIfNeeded();
      await ref
          .read(cloudSyncSettingsHookProvider)
          .setLibraryReminderMinutes(state.selectedLibMinutes);
    } catch (e) {
      debugPrint('⚠️ 图书馆提醒设置失败: $e');
    } finally {
      state = state.copyWith(busy: false);
    }
  }

  Future<void> handleStepTimetableSubscription(bool enable) async {
    if (state.busy || !enable) return;
    state = state.copyWith(busy: true);
    try {
      await ref
          .read(cloudSyncSettingsHookProvider)
          .enableTimetableSubscription();
    } catch (e) {
      debugPrint('⚠️ 课表订阅设置失败: $e');
    } finally {
      state = state.copyWith(busy: false);
    }
  }
}
