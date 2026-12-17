import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/adapters/host_ports_adapters.dart';
import '../../core/contracts/agenda_contracts.dart';
import '../../core/contracts/backup_contracts.dart';
import '../../core/contracts/settings_contracts.dart';
import '../../core/contracts/xgxt_session_contract.dart';
import '../../core/network/cookie_manager.dart';
import '../../core/network/dio_client.dart';
import '../../core/network/server_api_client.dart';
import '../../core/services/app_settings_service.dart';
import '../../core/state/campus_proxy_provider.dart';
import '../../core/state/session_lifecycle_registry.dart';
import '../../features/cloudisk/services/cloud_backup_contracts.dart';
import '../../features/cloudisk/services/cloud_backup_manager.dart';
import '../../features/exam/providers/exam_provider.dart';
import 'package:chilleast_core/chilleast_core.dart';
import '../../features/homework/providers/homework_provider.dart';
import '../../features/profile/providers/settings_provider.dart';
import '../../features/xgxt/services/xgxt_login_service.dart';
import '../app_settings_bootstrap.dart';
import '../bootstrap/startup_tasks.dart';
import '../session_lifecycle_bootstrap.dart';

class _AppNotificationRescheduler implements NotificationRescheduler {
  final Ref _ref;
  const _AppNotificationRescheduler(this._ref);

  @override
  Future<void> rescheduleNotifications() =>
      _ref.read(settingsProvider.notifier).rescheduleNotifications();
}

class _AppTimetableSettingsContract implements TimetableSettingsContract {
  final Ref _ref;
  const _AppTimetableSettingsContract(this._ref);

  @override
  int get courseReminderMinutes => _ref.watch(settingsProvider).reminderMinutes;

  @override
  Future<void> setReminderMinutes(int minutes) =>
      _ref.read(settingsProvider.notifier).setReminderMinutes(minutes);

  @override
  Future<void> setManualFirstWeekMonday(DateTime monday) =>
      _ref.read(settingsProvider.notifier).setManualFirstWeekMonday(monday);
}

class _AppXgxtSessionContract implements XgxtSessionContract {
  final Ref _ref;
  const _AppXgxtSessionContract(this._ref);

  @override
  Future<void> performXgxtCasLogin() => XgxtLoginService(
        dioClient: _ref.read(dioClientProvider),
        cookieManager: _ref.read(appCookieManagerProvider),
      ).performXgxtCasLogin();
}

/// App-layer [CloudBackupSerializer] backed by [BackupExportService] via [profile] or direct import.
/// Note: kept in [core_contract_overrides.dart] alongside [AppCloudBackupHook].
/// App-layer [CloudBackupHook] backed by an injected [CloudBackupManager].
class AppCloudBackupHook implements CloudBackupHook {
  final CloudBackupManager _manager;
  const AppCloudBackupHook(this._manager);

  @override
  void markDirty() => _manager.markDirty();

  @override
  Future<bool> initialSync() async {
    final result = await _manager.initialSync();
    return result.outcome != InitialSyncOutcome.failed;
  }

  @override
  Future<void> syncNow() async {
    await _manager.initialSync();
  }
}

Future<void> appCloudSessionRelogin(String username, String password) async {
  await startupCampusApi.sessionManager.loginWithCredentials(
    username,
    password,
    saveCredentials: false,
  );
}

/// Core infrastructure and cross-feature contract overrides.
List<Override> buildCoreContractOverrides() {
  return [
    // Network & core API singletons initialized during AppBootstrap
    serverApiClientProvider.overrideWithValue(startupServerClient),
    webVpnProxyControllerProvider.overrideWithValue(startupProxyController),
    campusApiProvider.overrideWithValue(startupCampusApi),
    appCookieManagerProvider.overrideWithValue(startupCookieManager),
    dioClientProvider.overrideWithValue(startupDioClient),

    // Core contracts
    sessionLifecycleHooksProvider.overrideWithValue(buildSessionLifecycleHooks()),
    appSettingsHooksProvider.overrideWith(buildAppSettingsHooks),
    cloudBackupHookProvider.overrideWith(
      (ref) => AppCloudBackupHook(ref.watch(cloudBackupManagerProvider)),
    ),
    notificationReschedulerProvider.overrideWith(
      (ref) => _AppNotificationRescheduler(ref),
    ),
    timetableSettingsContractProvider.overrideWith(
      (ref) => _AppTimetableSettingsContract(ref),
    ),
    xgxtSessionContractProvider.overrideWith(
      (ref) => _AppXgxtSessionContract(ref),
    ),
    agendaExamsProvider.overrideWith((ref) {
      return ref.watch(examProvider).whenData(
            (exams) => exams
                .map(
                  (e) => AgendaExamItem(
                    id: e.id,
                    courseName: e.courseName.isNotEmpty ? e.courseName : e.title,
                    startTime: e.startTime,
                    endTime: e.endTime,
                    timeDisplay:
                        e.rawTimeStrs.isNotEmpty ? e.rawTimeStrs.first : '',
                    location: e.location ?? '',
                    status: e.status,
                    isManual: e.isManual,
                    isFinished: e.endTime != null &&
                        e.endTime!.isBefore(DateTime.now()),
                  ),
                )
                .toList(),
          );
    }),
    agendaHomeworksProvider.overrideWith((ref) {
      return ref.watch(homeworkProvider).whenData(
            (homeworks) => homeworks
                .map(
                  (h) => AgendaHomeworkItem(
                    id: h.id,
                    title: h.title,
                    courseName: h.courseName,
                    dueDate: h.endTime,
                    isCompleted: h.status != HomeworkStatus.pending,
                  ),
                )
                .toList(),
          );
    }),
  ];
}
