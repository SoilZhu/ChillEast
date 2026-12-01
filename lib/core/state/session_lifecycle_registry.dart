import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Feature-agnostic authentication gateway used by [AuthNotifier].
abstract class SessionAuthGateway {
  Future<bool> hasValidPersistedSession();

  Future<void> silentLogin({String? username, String? password});

  Future<Map<String, String?>> fetchFullUserInfo();

  Future<void> login(String username, String password);

  Future<void> logout();
}

/// Safe default gateway when feature bootstrap has not been registered.
class NoopSessionAuthGateway implements SessionAuthGateway {
  const NoopSessionAuthGateway();

  @override
  Future<bool> hasValidPersistedSession() async => false;

  @override
  Future<void> silentLogin({String? username, String? password}) async {}

  @override
  Future<Map<String, String?>> fetchFullUserInfo() async => const {};

  @override
  Future<void> login(String username, String password) async {}

  @override
  Future<void> logout() async {}
}

/// Named async cleanup step invoked during logout.
class SessionCleanupTask {
  final String name;
  final Future<void> Function(Ref ref) run;

  const SessionCleanupTask({
    required this.name,
    required this.run,
  });
}

typedef SessionAuthGatewayFactory = SessionAuthGateway Function(Ref ref);
typedef SessionOnboardingPromptHook = Future<void> Function(Ref ref);
typedef SessionCloudRestoreHook = Future<bool> Function(
  Ref ref,
  bool Function() isMounted,
);
typedef SessionPostLoginRefreshHook = void Function(
  Ref ref, {
  required String? username,
  required bool includeLibrary,
});
typedef SessionTimetableSyncHook = Future<void> Function(Ref ref);

/// Feature-agnostic lifecycle hooks injected at app startup via
/// [SessionLifecycleRegistry].
class SessionLifecycleHooks {
  final SessionAuthGatewayFactory authGatewayFactory;
  final SessionOnboardingPromptHook? onManualLoginSuccess;
  final SessionCloudRestoreHook? pullAndApplyCloudBackup;
  final SessionPostLoginRefreshHook? refreshFeatureDataOnLogin;
  final SessionTimetableSyncHook? syncTimetableSilently;
  final List<SessionCleanupTask> logoutCleanupTasks;

  const SessionLifecycleHooks({
    this.authGatewayFactory = _defaultAuthGatewayFactory,
    this.onManualLoginSuccess,
    this.pullAndApplyCloudBackup,
    this.refreshFeatureDataOnLogin,
    this.syncTimetableSilently,
    this.logoutCleanupTasks = const [],
  });

  static SessionAuthGateway _defaultAuthGatewayFactory(Ref ref) =>
      const NoopSessionAuthGateway();

  /// Resolves the active [SessionAuthGateway] for the given Riverpod [ref].
  SessionAuthGateway resolveAuthGateway(Ref ref) => authGatewayFactory(ref);
}

/// Riverpod access point for [SessionLifecycleHooks], overridden in the
/// root [ProviderScope] (or per-container in tests).
final sessionLifecycleHooksProvider = Provider<SessionLifecycleHooks>((ref) {
  return const SessionLifecycleHooks();
});

/// Provides the active [SessionAuthGateway] without coupling feature services
/// directly to `features/auth`.
final sessionAuthGatewayProvider = Provider<SessionAuthGateway>((ref) {
  return ref.watch(sessionLifecycleHooksProvider).resolveAuthGateway(ref);
});
