import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_constants.dart';
import '../core/state/session_lifecycle_registry.dart';
import '../features/auth/providers/auth_provider.dart';
import '../features/cloudisk/screens/cloud_sync_prompt_screen.dart';
import '../features/cloudisk/services/cloud_backup_manager.dart';
import '../features/dormitory/services/dormitory_service.dart';
import '../features/exam/providers/exam_provider.dart';
import '../features/exam/services/exam_storage.dart';
import '../features/homework/providers/homework_provider.dart';
import '../features/leave/providers/leave_cache_provider.dart';
import '../features/library/providers/library_provider.dart';
import '../features/library/services/library_storage.dart';
import '../features/notice/providers/notice_provider.dart';
import '../features/profile/providers/personal_info_provider.dart';
import '../features/profile/providers/settings_provider.dart';
import '../features/profile/services/backup_provider_refresh.dart';
import '../features/questionnaire/providers/questionnaire_cache_provider.dart';
import '../features/repairs/providers/repair_cache_provider.dart';
import '../features/timetable/providers/timetable_status_provider.dart';
import '../features/timetable/services/timetable_service.dart';
import '../features/timetable/services/timetable_storage.dart';
import '../features/timetable/services/timetable_subscription_service.dart';
import '../features/workspace/providers/campus_card_cache_provider.dart';
import '../features/workspace/providers/electricity_cache_provider.dart';
import '../features/workspace/services/campus_card_service.dart';
import '../features/workspace/services/electricity_service.dart';
import '../features/workspace/services/hot_water_service.dart';

class _AuthServiceGateway implements SessionAuthGateway {
  final AuthService _authService;

  const _AuthServiceGateway(this._authService);

  @override
  Future<bool> hasValidPersistedSession() =>
      _authService.hasValidPersistedSession();

  @override
  Future<void> silentLogin({String? username, String? password}) =>
      _authService.silentLogin(username: username, password: password);

  @override
  Future<Map<String, String?>> fetchFullUserInfo() =>
      _authService.fetchFullUserInfo();

  @override
  Future<void> login(String username, String password) =>
      _authService.login(username, password);

  @override
  Future<void> logout() => _authService.logout();
}

/// Builds feature-layer auth, sync, and logout cleanup implementations for
/// [sessionLifecycleHooksProvider].
SessionLifecycleHooks buildSessionLifecycleHooks() {
  return SessionLifecycleHooks(
    authGatewayFactory: (ref) =>
        _AuthServiceGateway(ref.read(authServiceProvider)),
    onManualLoginSuccess: _onManualLoginSuccess,
    pullAndApplyCloudBackup: _pullAndApplyCloudBackup,
    refreshFeatureDataOnLogin: _refreshFeatureDataOnLogin,
    syncTimetableSilently: _syncTimetableSilently,
    logoutCleanupTasks: [
      SessionCleanupTask(
        name: 'clear notice cache',
        run: (ref) async {
          ref.read(noticeProvider.notifier).clear();
        },
      ),
      SessionCleanupTask(
        name: 'delete timetable data',
        run: (ref) async {
          final storage = TimetableStorage();
          await storage.deleteTimetable();
          await storage.deleteMetadata();
          await storage.deleteCourseList();
          await storage.deleteRawCourseList();
          await storage.deleteRules();
          await ref.read(timetableStatusProvider.notifier).refresh();
        },
      ),
      SessionCleanupTask(
        name: 'clear homework',
        run: (ref) => ref.read(homeworkProvider.notifier).clearAll(),
      ),
      SessionCleanupTask(
        name: 'delete exam list',
        run: (ref) async {
          await ExamStorage().deleteExamList();
          await ref.read(examProvider.notifier).refresh();
        },
      ),
      SessionCleanupTask(
        name: 'clear subscription',
        run: (_) => TimetableSubscriptionService().clearSubscriptionOnLogout(),
      ),
      SessionCleanupTask(
        name: 'clear questionnaire cache',
        run: (ref) => ref.read(questionnaireCacheProvider.notifier).clear(),
      ),
      SessionCleanupTask(
        name: 'clear leave cache',
        run: (ref) => ref.read(leaveCacheProvider.notifier).clear(),
      ),
      SessionCleanupTask(
        name: 'clear repair cache',
        run: (ref) => ref.read(repairCacheProvider.notifier).clear(),
      ),
      SessionCleanupTask(
        name: 'clear campus card session',
        run: (ref) async {
          ref.read(campusCardCacheProvider.notifier).clear();
          await ref.read(campusCardServiceProvider).clearSession();
        },
      ),
      SessionCleanupTask(
        name: 'Clear saved electricity rooms on logout',
        run: (ref) async {
          ref.read(electricityCacheProvider.notifier).clear();
          await ref.read(electricityServiceProvider).clearAllSavedRooms();
        },
      ),
      SessionCleanupTask(
        name: 'Clear saved hot water poscode on logout',
        run: (ref) => ref.read(hotWaterServiceProvider).clearSavedPoscode(),
      ),
      SessionCleanupTask(
        name: 'clear library reserves',
        run: (_) => LibraryStorage.clearReserves(),
      ),
      SessionCleanupTask(
        name: 'clear personal & dormitory info cache',
        run: (ref) async {
          await ref.read(studentProfileCacheClearerProvider)();
          await ref.read(dormitoryServiceProvider).clearCache();
        },
      ),
      SessionCleanupTask(
        name: 'resetOnLogout',
        run: (ref) => ref.read(cloudBackupManagerProvider).resetOnLogout(),
      ),
      SessionCleanupTask(
        name: 'Reload settings after logout',
        run: (ref) => ref.read(settingsProvider.notifier).reload(),
      ),
    ],
  );
}

Future<void> _onManualLoginSuccess(Ref ref) async {
  // 手动登录成功且未看过当前版本引导时，推一屏推荐向导
  final prefs = await SharedPreferences.getInstance();
  final lastSeen =
      prefs.getInt(CloudSyncPromptScreen.kLastSeenGuideVersionKey) ?? 0;
  if (lastSeen < CloudSyncPromptScreen.kCurrentOnboardingGuideVersion) {
    ref.read(cloudSyncPromptPendingProvider.notifier).setPending(true);
  }
}

Future<bool> _pullAndApplyCloudBackup(
  Ref ref,
  bool Function() isMounted,
) async {
  final backup =
      await ref.read(cloudBackupManagerProvider).pullLatestOnStartup();
  if (backup != null && isMounted()) {
    await BackupProviderRefresh.refreshAfterRestore(ref, backup);
    return true;
  }
  return false;
}

void _refreshFeatureDataOnLogin(
  Ref ref, {
  required String? username,
  required bool includeLibrary,
}) {
  if (username != null) {
    unawaited(ref.read(homeworkProvider.notifier).refresh(username));
    unawaited(ref.read(noticeProvider.notifier).refresh());
  }
  if (includeLibrary) {
    unawaited(ref.read(cachedLibraryReserveProvider.notifier).refresh());
  }
  unawaited(ref.read(campusCardServiceProvider).authenticate());
}

Future<void> _syncTimetableSilently(Ref ref) async {
  final logger = Logger();
  try {
    final prefs = await SharedPreferences.getInstance();
    final autoSync =
        prefs.getBool(SettingsNotifier.timetableAutoSyncKey) ?? true;
    if (!autoSync) {
      logger.i('📅 Timetable auto-sync disabled, skipping.');
      return;
    }

    ref.read(timetableSyncInProgressProvider.notifier).setInProgress(true);
    logger.i('📅 Starting background timetable sync...');

    await ref.read(timetableServiceProvider).downloadAndSaveTimetable(
      semester: AppConstants.defaultSemester,
      firstWeekMonday: null,
    );

    // 同步后重排上课提醒，避免新课表与旧提醒不一致
    try {
      await ref.read(settingsProvider.notifier).rescheduleNotifications();
    } catch (e) {
      logger.w('⚠️ Reschedule after timetable sync failed: $e');
    }

    logger.i('✅ Background timetable sync success');
  } catch (e) {
    logger.w('⚠️ Background timetable sync failed: $e');
  } finally {
    ref.read(timetableSyncInProgressProvider.notifier).setInProgress(false);
    // 无论后台同步成功或失败完成，均显式调用 refresh 广播课表状态变更，退出转圈
    try {
      await ref.read(timetableStatusProvider.notifier).refresh();
    } catch (e) {
      logger.w('⚠️ Refresh timetableStatusProvider failed: $e');
    }
  }
}
