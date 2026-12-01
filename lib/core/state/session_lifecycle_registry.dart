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

/// Global registry decoupling `core/state` from feature modules via dependency
/// inversion.
class SessionLifecycleRegistry {
  SessionLifecycleRegistry._();

  static final SessionLifecycleRegistry instance = SessionLifecycleRegistry._();

  SessionLifecycleHooks _hooks = const SessionLifecycleHooks();
  bool _isConfigured = false;

  SessionLifecycleHooks get hooks => _hooks;
  bool get isConfigured => _isConfigured;

  /// Registers feature-layer implementations during app or test startup.
  void configure(SessionLifecycleHooks hooks) {
    _hooks = hooks;
    _isConfigured = true;
  }

  /// Restores safe no-op hooks (primarily for isolated unit tests).
  void reset() {
    _hooks = const SessionLifecycleHooks();
    _isConfigured = false;
  }
}

/// Riverpod access point for [SessionLifecycleHooks], allowing per-container
/// overrides in tests.
final sessionLifecycleHooksProvider = Provider<SessionLifecycleHooks>((ref) {
  return SessionLifecycleRegistry.instance.hooks;
});

/// Provides the active [SessionAuthGateway] without coupling feature services
/// directly to `features/auth`.
final sessionAuthGatewayProvider = Provider<SessionAuthGateway>((ref) {
  return ref.watch(sessionLifecycleHooksProvider).resolveAuthGateway(ref);
});
