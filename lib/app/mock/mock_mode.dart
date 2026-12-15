import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/state/auth_state.dart';

/// Compile-time switch enabled via `--dart-define=CHILLEAST_MOCK=true`.
const bool kChilleastMockMode = bool.fromEnvironment('CHILLEAST_MOCK');

class _MockAuthNotifier extends AuthNotifier {
  @override
  AuthState build() {
    return const AuthState(
      status: AuthStatus.authenticated,
      username: '2020000001',
      realName: 'Mock Student',
      uid: 'mock-uid',
      isInitialized: true,
    );
  }
}

/// Provider overrides used when running under `CHILLEAST_MOCK=true`.
List<Override> buildMockProviderOverrides() {
  return [
    authStateProvider.overrideWith(_MockAuthNotifier.new),
  ];
}
