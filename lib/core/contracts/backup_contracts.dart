import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Feature-agnostic interface for notifying the cloud backup system
/// that local persisted data has changed and needs syncing.
abstract class BackupDirtyNotifier {
  void markDirty();
}

/// Feature-agnostic contract for cloud backup operations needed outside
/// the cloudisk feature (e.g., settings, onboarding, lifecycle sync).
abstract class CloudBackupHook implements BackupDirtyNotifier {
  static const String autoSyncToggleKey = 'cloud_backup_auto_sync';

  @override
  void markDirty();

  Future<bool> initialSync();

  Future<void> syncNow();
}

/// Default no-op implementation used when cloud backup is not wired.
class NoopCloudBackupHook implements CloudBackupHook {
  const NoopCloudBackupHook();

  @override
  void markDirty() {}

  @override
  Future<bool> initialSync() async => false;

  @override
  Future<void> syncNow() async {}
}

/// Riverpod provider exposing [CloudBackupHook] to features and core services.
/// Overridden in the root [ProviderScope] (or per-container in tests).
final cloudBackupHookProvider = Provider<CloudBackupHook>((ref) {
  return const NoopCloudBackupHook();
});

/// Riverpod provider exposing [BackupDirtyNotifier] for write-only dirty notifications.
final backupDirtyNotifierProvider = Provider<BackupDirtyNotifier>((ref) {
  return ref.watch(cloudBackupHookProvider);
});
