import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../storage/local_key_value_store.dart';
import '../utils/app_logger.dart';
import '../utils/secure_storage_helper.dart';

/// Bridges [LocalKeyValueStore] (SharedPreferences) to [KeyValueStore] from
/// `chilleast_core`.
class LocalKeyValueStoreAdapter implements KeyValueStore {
  const LocalKeyValueStoreAdapter(this._store);

  final LocalKeyValueStore _store;

  @override
  Future<String?> getString(String key) => _store.getString(key);

  @override
  Future<void> setString(String key, String value) =>
      _store.setString(key, value);

  @override
  Future<void> remove(String key) => _store.remove(key);
}

/// Bridges [SecureStorageHelper] (FlutterSecureStorage) to [CredentialStore]
/// from `chilleast_core`.
class SecureStorageCredentialStore implements CredentialStore {
  const SecureStorageCredentialStore(this._helper);

  final SecureStorageHelper _helper;

  @override
  Future<CampusCredentials?> readCredentials() async {
    final username = await _helper.getUsername();
    final password = await _helper.getPassword();
    if (username == null ||
        username.isEmpty ||
        password == null ||
        password.isEmpty) {
      return null;
    }
    return CampusCredentials(username: username, password: password);
  }

  @override
  Future<void> saveCredentials(CampusCredentials credentials) async {
    await _helper.saveUsername(credentials.username);
    await _helper.savePassword(credentials.password);
  }

  @override
  Future<void> clearCredentials() => _helper.clearCredentials();
}

/// Routes [CampusLogLevel] messages from `chilleast_core` to [AppLogger].
void appCampusLogger(CampusLogLevel level, String message) {
  final logger = AppLogger.instance;
  switch (level) {
    case CampusLogLevel.debug:
      logger.d(message);
    case CampusLogLevel.info:
      logger.i(message);
    case CampusLogLevel.warning:
      logger.w(message);
    case CampusLogLevel.error:
      logger.e(message);
  }
}

/// Riverpod provider for [KeyValueStore] backed by [localKeyValueStoreProvider].
final keyValueStoreProvider = Provider<KeyValueStore>((ref) {
  return LocalKeyValueStoreAdapter(ref.watch(localKeyValueStoreProvider));
});

/// Riverpod provider for [CredentialStore] backed by [secureStorageHelperProvider].
final credentialStoreProvider = Provider<CredentialStore>((ref) {
  return SecureStorageCredentialStore(ref.watch(secureStorageHelperProvider));
});

/// Riverpod provider for [CampusLogger] backed by [AppLogger].
final campusLoggerProvider = Provider<CampusLogger>((ref) => appCampusLogger);

/// Riverpod provider for [AuthGateway] backed by [HunauAuthGateway].
final authGatewayProvider = Provider<AuthGateway>((ref) {
  final logger = ref.watch(campusLoggerProvider);
  return HunauAuthGateway(
    clientFactory: (jar) => CampusHttpClient(cookieJar: jar, logger: logger),
  );
});

/// Riverpod provider for the unified [CampusApi] composition root.
final campusApiProvider = Provider<CampusApi>((ref) {
  return CampusApi(
    keyValueStore: ref.watch(keyValueStoreProvider),
    authGateway: ref.watch(authGatewayProvider),
    credentialStore: ref.watch(credentialStoreProvider),
    logger: ref.watch(campusLoggerProvider),
  );
});

/// Riverpod provider for [CampusSessionManager] backed by [campusApiProvider].
final campusSessionManagerProvider = Provider<CampusSessionManager>((ref) {
  return ref.watch(campusApiProvider).sessionManager;
});

/// Riverpod provider for the shared [SessionDio] backed by [campusApiProvider].
final sessionDioProvider = Provider<SessionDio>((ref) {
  return ref.watch(campusApiProvider).sessionDio;
});
