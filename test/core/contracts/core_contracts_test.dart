import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ChillEast/core/contracts/agenda_contracts.dart';
import 'package:ChillEast/core/contracts/backup_contracts.dart';
import 'package:ChillEast/core/contracts/settings_contracts.dart';
import 'package:ChillEast/core/contracts/xgxt_session_contract.dart';
import 'package:ChillEast/core/network/cookie_manager.dart';
import 'package:ChillEast/core/network/dio_client.dart';
import 'package:ChillEast/core/services/app_settings_service.dart';
import 'package:ChillEast/core/services/course_live_service.dart';
import 'package:ChillEast/core/services/flyme_live_service.dart';
import 'package:ChillEast/core/services/live_scheduler.dart';
import 'package:ChillEast/core/services/notification_service.dart';
import 'package:ChillEast/core/services/update_service.dart';
import 'package:ChillEast/core/services/webview_cache_service.dart';
import 'package:ChillEast/core/services/ydjwxt_auth_service.dart';
import 'package:ChillEast/core/utils/secure_storage_helper.dart';

class _FakeCloudBackupHook implements CloudBackupHook {
  int dirtyCount = 0;
  int syncCount = 0;

  @override
  void markDirty() => dirtyCount++;

  @override
  Future<bool> initialSync() async => true;

  @override
  Future<void> syncNow() async {
    syncCount++;
  }
}

class _FakeXgxtSession implements XgxtSessionContract {
  int loginCount = 0;

  @override
  Future<void> performXgxtCasLogin() async {
    loginCount++;
  }
}

class _FakeRescheduler implements NotificationRescheduler {
  int count = 0;

  @override
  Future<void> rescheduleNotifications() async {
    count++;
  }
}

void main() {
  group('Core Contracts', () {
    test('cloudBackupHookProvider defaults to no-op and can be overridden', () async {
      final defaultContainer = ProviderContainer();
      addTearDown(defaultContainer.dispose);
      defaultContainer.read(backupDirtyNotifierProvider).markDirty();
      await defaultContainer.read(cloudBackupHookProvider).syncNow();
      expect(await defaultContainer.read(cloudBackupHookProvider).initialSync(), isFalse);

      final hook = _FakeCloudBackupHook();
      final container = ProviderContainer(
        overrides: [cloudBackupHookProvider.overrideWithValue(hook)],
      );
      addTearDown(container.dispose);

      container.read(backupDirtyNotifierProvider).markDirty();
      await container.read(cloudBackupHookProvider).syncNow();
      final initial = await container.read(cloudBackupHookProvider).initialSync();

      expect(hook.dirtyCount, 1);
      expect(hook.syncCount, 1);
      expect(initial, isTrue);
    });

    test('xgxtSessionContractProvider throws unless overridden', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(
        () => container.read(xgxtSessionContractProvider),
        throwsA(anything),
      );

      final fake = _FakeXgxtSession();
      final overridden = ProviderContainer(
        overrides: [xgxtSessionContractProvider.overrideWithValue(fake)],
      );
      addTearDown(overridden.dispose);

      overridden.read(xgxtSessionContractProvider).performXgxtCasLogin();
      expect(fake.loginCount, 1);
    });

    test('notificationReschedulerProvider defaults to no-op and can be overridden', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(notificationReschedulerProvider).rescheduleNotifications();

      final fake = _FakeRescheduler();
      final overridden = ProviderContainer(
        overrides: [notificationReschedulerProvider.overrideWithValue(fake)],
      );
      addTearDown(overridden.dispose);

      await overridden.read(notificationReschedulerProvider).rescheduleNotifications();
      expect(fake.count, 1);
    });

    test('agenda providers default to empty lists', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(agendaExamsProvider).value, isEmpty);
      expect(container.read(agendaHomeworksProvider).value, isEmpty);
    });
  });

  group('Core DI (non-singleton instances)', () {
    test('core services are distinct instances per construction and cached per ProviderContainer', () {
      expect(identical(SecureStorageHelper(), SecureStorageHelper()), isFalse);
      expect(identical(AppCookieManager(), AppCookieManager()), isFalse);
      expect(identical(DioClient(), DioClient()), isFalse);
      expect(identical(NotificationService(), NotificationService()), isFalse);
      expect(identical(LiveScheduler(), LiveScheduler()), isFalse);
      expect(identical(UpdateService(), UpdateService()), isFalse);
      expect(identical(YdjwxtAuthService(), YdjwxtAuthService()), isFalse);
      expect(identical(CourseLiveService(), CourseLiveService()), isFalse);

      final c1 = ProviderContainer();
      final c2 = ProviderContainer();
      addTearDown(c1.dispose);
      addTearDown(c2.dispose);

      expect(
        identical(c1.read(dioClientProvider), c1.read(dioClientProvider)),
        isTrue,
      );
      expect(
        identical(c1.read(dioClientProvider), c2.read(dioClientProvider)),
        isFalse,
      );
      expect(
        identical(
          c1.read(appSettingsServiceProvider),
          c2.read(appSettingsServiceProvider),
        ),
        isFalse,
      );
      expect(c1.read(flymeLiveServiceProvider), isA<FlymeLiveService>());
      expect(c1.read(webviewCacheServiceProvider), isA<WebViewCacheService>());
    });
  });
}
