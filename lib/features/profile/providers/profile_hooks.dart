import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/notification_service.dart';
import 'settings_provider.dart';

/// 云备份首次同步结果状态（与 cloudisk 解耦）。
enum CloudSyncOutcome { pulled, pushed, failed }

class CloudSyncResult {
  final CloudSyncOutcome outcome;
  final Map<String, dynamic>? backup;

  const CloudSyncResult(this.outcome, [this.backup]);
}

/// 通知重排程扩展钩子：由各业务 feature / app 层注入，避免 profile 直接依赖各功能模块。
typedef NotificationRescheduleHook = Future<void> Function(
  NotificationService notificationService,
  SettingsState settings,
);

/// 备份恢复后刷新其他 feature Provider 的钩子。
typedef BackupExtraRefreshHook = Future<void> Function(
  dynamic ref,
  Map<String, dynamic> backup,
);

/// 课表存储相关操作钩子（由 app 层注入 TimetableStorage 实现）。
class ProfileTimetableStorageHook {
  final Future<DateTime?> Function()? _readManualFirstWeekMonday;
  final Future<void> Function(DateTime monday)? _saveManualFirstWeekMonday;
  final Future<DateTime?> Function()? _resolveFirstWeekMonday;
  final Future<void> Function()? _clearTimetableOnAutoSyncDisabled;
  final Future<void> Function({required String semester})?
      _downloadAndSaveTimetable;

  const ProfileTimetableStorageHook({
    Future<DateTime?> Function()? readManualFirstWeekMonday,
    Future<void> Function(DateTime monday)? saveManualFirstWeekMonday,
    Future<DateTime?> Function()? resolveFirstWeekMonday,
    Future<void> Function()? clearTimetableOnAutoSyncDisabled,
    Future<void> Function({required String semester})? downloadAndSaveTimetable,
  })  : _readManualFirstWeekMonday = readManualFirstWeekMonday,
        _saveManualFirstWeekMonday = saveManualFirstWeekMonday,
        _resolveFirstWeekMonday = resolveFirstWeekMonday,
        _clearTimetableOnAutoSyncDisabled = clearTimetableOnAutoSyncDisabled,
        _downloadAndSaveTimetable = downloadAndSaveTimetable;

  Future<DateTime?> readManualFirstWeekMonday() async =>
      _readManualFirstWeekMonday?.call();

  Future<void> saveManualFirstWeekMonday(DateTime monday) async =>
      _saveManualFirstWeekMonday?.call(monday);

  Future<DateTime?> resolveFirstWeekMonday() async =>
      _resolveFirstWeekMonday?.call();

  Future<void> clearTimetableOnAutoSyncDisabled() async =>
      _clearTimetableOnAutoSyncDisabled?.call();

  Future<void> downloadAndSaveTimetable({required String semester}) async =>
      _downloadAndSaveTimetable?.call(semester: semester);
}

/// 课表云端订阅相关操作钩子（由 app 层注入 TimetableSubscriptionService 实现）。
class ProfileTimetableSubscriptionHook {
  final Future<void> Function(bool enabled)? _setEnabled;
  final Future<String?> Function()? _getUuid;
  final Future<String> Function()? _resetUuid;
  final String Function(String uuid)? _buildSubscriptionUrl;

  const ProfileTimetableSubscriptionHook({
    Future<void> Function(bool enabled)? setEnabled,
    Future<String?> Function()? getUuid,
    Future<String> Function()? resetUuid,
    String Function(String uuid)? buildSubscriptionUrl,
  })  : _setEnabled = setEnabled,
        _getUuid = getUuid,
        _resetUuid = resetUuid,
        _buildSubscriptionUrl = buildSubscriptionUrl;

  Future<void> setEnabled(bool enabled) async => _setEnabled?.call(enabled);

  Future<String?> getUuid() async => _getUuid?.call();

  Future<String> resetUuid() async => (await _resetUuid?.call()) ?? '';

  String buildSubscriptionUrl(String uuid) =>
      _buildSubscriptionUrl?.call(uuid) ?? '';
}

/// 标记云备份脏数据的回调（由 app 层 override 接入 CloudBackupManager.markDirty）。
final profileCloudBackupMarkDirtyProvider =
    Provider<VoidCallback>((ref) => () {});

/// 触发云备份首次同步的回调（由 app 层 override 接入 CloudBackupManager.initialSync）。
final profileCloudBackupInitialSyncProvider =
    Provider<Future<CloudSyncResult?> Function()>((ref) => () async => null);

/// 课表存储钩子 Provider。
final profileTimetableStorageHookProvider =
    Provider<ProfileTimetableStorageHook>(
  (ref) => const ProfileTimetableStorageHook(),
);

/// 课表订阅钩子 Provider。
final profileTimetableSubscriptionHookProvider =
    Provider<ProfileTimetableSubscriptionHook>(
  (ref) => const ProfileTimetableSubscriptionHook(),
);

/// 通知重排程钩子列表 Provider（课程/考试/作业/图书馆各功能模块）。
final profileNotificationRescheduleHooksProvider =
    Provider<List<NotificationRescheduleHook>>((ref) => const []);

/// 备份恢复后其他 feature 的刷新钩子列表 Provider。
final profileBackupExtraRefreshHooksProvider =
    Provider<List<BackupExtraRefreshHook>>((ref) => const []);

/// 登录弹窗构建器（由 app 层 override 接入 LoginScreen，为空时回退到 `/login` 路由）。
final profileLoginSheetBuilderProvider =
    Provider<WidgetBuilder?>((ref) => null);
