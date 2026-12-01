import 'package:meta/meta.dart';

/// Severity level for [CampusLogger] messages.
enum CampusLogLevel {
  debug,
  info,
  warning,
  error,
}

/// Optional logging callback supplied by the host application.
typedef CampusLogger = void Function(CampusLogLevel level, String message);

/// Immutable user credentials used by [CredentialStore] and session managers.
@immutable
class CampusCredentials {
  const CampusCredentials({
    required this.username,
    required this.password,
  });

  final String username;
  final String password;

  bool get isValid => username.trim().isNotEmpty && password.isNotEmpty;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CampusCredentials &&
          runtimeType == other.runtimeType &&
          username == other.username &&
          password == other.password;

  @override
  int get hashCode => Object.hash(username, password);
}

/// Host-provided asynchronous credential storage port.
abstract interface class CredentialStore {
  Future<CampusCredentials?> readCredentials();

  Future<void> saveCredentials(CampusCredentials credentials);

  Future<void> clearCredentials();
}

/// In-memory [CredentialStore] implementation for tests and stateless servers.
class InMemoryCredentialStore implements CredentialStore {
  InMemoryCredentialStore([this._credentials]);

  CampusCredentials? _credentials;

  @override
  Future<CampusCredentials?> readCredentials() async => _credentials;

  @override
  Future<void> saveCredentials(CampusCredentials credentials) async {
    _credentials = credentials;
  }

  @override
  Future<void> clearCredentials() async {
    _credentials = null;
  }
}

/// Host-provided asynchronous key-value persistence port.
abstract interface class KeyValueStore {
  Future<String?> getString(String key);

  Future<void> setString(String key, String value);

  Future<void> remove(String key);
}

/// In-memory [KeyValueStore] implementation for tests, mocks, and demos.
class InMemoryKeyValueStore implements KeyValueStore {
  InMemoryKeyValueStore([Map<String, String>? initialValues])
      : _store = Map<String, String>.from(initialValues ?? const {});

  final Map<String, String> _store;

  /// Read-only view of currently stored key-value pairs.
  Map<String, String> get snapshot => Map<String, String>.unmodifiable(_store);

  @override
  Future<String?> getString(String key) async => _store[key];

  @override
  Future<void> setString(String key, String value) async {
    _store[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    _store.remove(key);
  }
}

/// Host-provided authentication delegate for electricity API calls.
abstract class ElectricitySessionDelegate {
  /// Current authenticated `openid`, or `null` if not yet established.
  String? get openid;

  /// Campus card `idserial` required for recharge calls (`userlastbind` and
  /// `createPreThirdTrade`). Defaults to `null` for read-only delegates.
  String? get idserial => null;

  /// Ensures the upstream session is authenticated and returns the active
  /// `openid`. When [force] is `true`, forces a session refresh.
  Future<String?> ensureAuthenticated({bool force = false});
}

/// Host-provided token delegate for YDJWXT (移动教务系统) API calls.
abstract class YdjwxtTokenDelegate {
  /// Returns an active YDJWXT `token`. When [forceRefresh] is `true`, forces
  /// re-authentication / token refresh.
  Future<String> getToken({bool forceRefresh = false});
}
