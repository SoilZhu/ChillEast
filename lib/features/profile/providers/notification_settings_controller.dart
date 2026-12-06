import '../../../core/platform/platform_info.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/services/course_live_service.dart';
import '../../../core/services/flyme_live_service.dart';
import '../../../core/services/notification_service.dart';
import 'settings_provider.dart';

enum LiveNotificationKind { courseLive, flymeLive }

enum LiveToggleOutcome {
  notSupported,
  permissionDenied,
  enabledWithMutuallyExclusiveDisabled,
  enabled,
  disabled,
}

enum LiveTestOutcome {
  notSupported,
  retracted,
  sent,
  failed,
}

class LiveSectionState {
  final bool? supported;
  final bool notifOn;
  final bool busy;
  final bool testing;

  const LiveSectionState({
    this.supported,
    this.notifOn = false,
    this.busy = false,
    this.testing = false,
  });

  LiveSectionState copyWith({
    bool? supported,
    bool? notifOn,
    bool? busy,
    bool? testing,
  }) {
    return LiveSectionState(
      supported: supported ?? this.supported,
      notifOn: notifOn ?? this.notifOn,
      busy: busy ?? this.busy,
      testing: testing ?? this.testing,
    );
  }
}

final liveSectionControllerProvider = NotifierProvider.autoDispose
    .family<LiveSectionController, LiveSectionState, LiveNotificationKind>(
  LiveSectionController.new,
);

class LiveSectionController
    extends AutoDisposeFamilyNotifier<LiveSectionState, LiveNotificationKind> {
  @override
  LiveSectionState build(LiveNotificationKind arg) {
    Future.microtask(refreshStatus);
    return const LiveSectionState();
  }

  Future<bool> _isSupported() {
    return arg == LiveNotificationKind.courseLive
        ? ref.read(courseLiveServiceProvider).isSupported()
        : ref.read(flymeLiveServiceProvider).isSupported();
  }

  Future<bool> _areNotificationsEnabled() {
    return arg == LiveNotificationKind.courseLive
        ? ref.read(courseLiveServiceProvider).areNotificationsEnabled()
        : ref.read(flymeLiveServiceProvider).areNotificationsEnabled();
  }

  Future<bool> _openNotificationSettings() {
    return arg == LiveNotificationKind.courseLive
        ? ref.read(courseLiveServiceProvider).openNotificationSettings()
        : ref.read(flymeLiveServiceProvider).openNotificationSettings();
  }

  Future<bool> _startTest() {
    return arg == LiveNotificationKind.courseLive
        ? ref.read(courseLiveServiceProvider).startTest()
        : ref.read(flymeLiveServiceProvider).startTest();
  }

  Future<void> _cancelTest() {
    return arg == LiveNotificationKind.courseLive
        ? ref.read(courseLiveServiceProvider).cancelTest()
        : ref.read(flymeLiveServiceProvider).cancelTest();
  }

  Future<void> refreshStatus() async {
    final supported = await _isSupported();
    var notifOn = false;
    if (supported) {
      notifOn = await _areNotificationsEnabled();
    }
    state = state.copyWith(supported: supported, notifOn: notifOn);
  }

  Future<LiveToggleOutcome> toggle(bool value) async {
    if (state.supported != true) return LiveToggleOutcome.notSupported;
    if (value) {
      final on = await _areNotificationsEnabled();
      if (!on) {
        final granted = await ref
            .read(notificationServiceProvider)
            .requestNotificationsPermission();
        await refreshStatus();
        if (granted != true) return LiveToggleOutcome.permissionDenied;
      }
    }

    final settings = ref.read(settingsProvider);
    final notifier = ref.read(settingsProvider.notifier);
    if (arg == LiveNotificationKind.courseLive) {
      final flymeWasOn = settings.flymeLiveEnabled;
      await notifier.setCourseLiveEnabled(value);
      if (value && flymeWasOn) {
        return LiveToggleOutcome.enabledWithMutuallyExclusiveDisabled;
      }
    } else {
      final courseWasOn = settings.courseLiveEnabled;
      await notifier.setFlymeLiveEnabled(value);
      if (value && courseWasOn) {
        return LiveToggleOutcome.enabledWithMutuallyExclusiveDisabled;
      }
    }
    return value ? LiveToggleOutcome.enabled : LiveToggleOutcome.disabled;
  }

  Future<bool> openSettings() async {
    if (state.busy || state.supported != true) return true;
    final ok = await _openNotificationSettings();
    if (ok) {
      await refreshStatus();
    }
    return ok;
  }

  Future<LiveTestOutcome> toggleTest() async {
    if (state.busy) return LiveTestOutcome.failed;
    if (state.supported != true) return LiveTestOutcome.notSupported;

    if (state.testing) {
      await _cancelTest();
      state = state.copyWith(testing: false);
      return LiveTestOutcome.retracted;
    }

    state = state.copyWith(busy: true);
    try {
      final on = await _areNotificationsEnabled();
      if (!on) {
        await ref
            .read(notificationServiceProvider)
            .requestNotificationsPermission();
      }
      final ok = await _startTest();
      await refreshStatus();
      if (ok) {
        state = state.copyWith(testing: true);
        return LiveTestOutcome.sent;
      }
      return LiveTestOutcome.failed;
    } finally {
      state = state.copyWith(busy: false);
    }
  }
}

/// 开启通知提醒时自动申请缺失的系统权限。
Future<void> ensureNotificationPermissionsIfNeeded(WidgetRef ref) async {
  try {
    if (AppPlatform.isIOS) {
      final status = await Permission.notification.status;
      if (!status.isGranted) {
        await Permission.notification.request();
      }
      return;
    }

    if (!AppPlatform.isAndroid) return;

    final notificationService = ref.read(notificationServiceProvider);
    final notifEnabled = await notificationService.areNotificationsEnabled();
    if (notifEnabled != true) {
      await notificationService.requestNotificationsPermission();
    }

    final canExact = await notificationService.canScheduleExactAlarms();
    if (canExact != true) {
      await notificationService.requestExactAlarmsPermission();
    }

    try {
      final status = await Permission.ignoreBatteryOptimizations.status;
      if (!status.isGranted) {
        await Permission.ignoreBatteryOptimizations.request();
      }
    } catch (_) {}
  } catch (_) {}
}
