import 'dart:async';
import 'dart:convert';

import '../contracts/campus_exception.dart';
import '../contracts/host_ports.dart';
import 'auth_gateway.dart';
import 'campus_cookie_jar.dart';
import 'campus_http_client.dart';
import 'portal_identity.dart';

/// Orchestrates pure-Dart campus authentication, cookie persistence, subsystem
/// CAS ticket exchange, YDJWXT OAuth tokens, and singleflight re-login.
class CampusSessionManager {
  CampusSessionManager({
    required AuthGateway authGateway,
    CredentialStore? credentialStore,
    CampusHttpClient? httpClient,
    CampusCookieJar? cookieJar,
    KeyValueStore? keyValueStore,
    CampusLogger? logger,
    this.cookieStorageKey = defaultCookieStorageKey,
    this.sessionTtl,
  })  : _authGateway = authGateway,
        _credentialStore = credentialStore,
        _keyValueStore = keyValueStore,
        _logger = logger,
        cookieJar = cookieJar ?? httpClient?.cookieJar ?? CampusCookieJar() {
    this.httpClient = httpClient ??
        CampusHttpClient(cookieJar: this.cookieJar, logger: logger);
  }

  static const String defaultCookieStorageKey = 'chilleast_core.session_cookies';

  final AuthGateway _authGateway;
  final CredentialStore? _credentialStore;
  final KeyValueStore? _keyValueStore;
  final CampusLogger? _logger;
  final String cookieStorageKey;
  final Duration? sessionTtl;

  final CampusCookieJar cookieJar;
  late final CampusHttpClient httpClient;

  PortalIdentity? _identity;
  DateTime? _sessionAcquiredAt;
  int _generation = 0;

  Future<AuthLoginResult>? _inFlightLogin;
  final Map<String, Future<void>> _inFlightSubsystems = {};
  Future<String>? _inFlightYdjwxtToken;

  String? _ydjwxtToken;
  DateTime? _ydjwxtTokenExpiry;

  PortalIdentity? get identity => _identity;
  bool get hasActiveCookies => cookieJar.isNotEmpty;
  String? get cachedYdjwxtToken => _ydjwxtToken;

  bool _isSessionExpired() {
    if (sessionTtl == null || _sessionAcquiredAt == null) return false;
    return DateTime.now().difference(_sessionAcquiredAt!) >= sessionTtl!;
  }

  /// Ensures an active authenticated session exists.
  ///
  /// Concurrent callers share a single in-flight login request (singleflight)
  /// to avoid triggering SSO rate limits.
  Future<AuthLoginResult> ensureAuthenticated({
    bool force = false,
    void Function(String message)? onProgress,
  }) async {
    if (!force) {
      if (cookieJar.isNotEmpty && !_isSessionExpired()) {
        return AuthLoginResult(cookieJar: cookieJar, identity: _identity);
      }
      if (cookieJar.isEmpty && _keyValueStore != null) {
        final restored = await _restoreCookiesFromStore();
        if (restored && cookieJar.isNotEmpty) {
          return AuthLoginResult(cookieJar: cookieJar, identity: _identity);
        }
      }
    }

    if (_inFlightLogin != null) {
      _logger?.call(CampusLogLevel.debug, 'Joining in-flight SSO login');
      return _inFlightLogin!;
    }

    final future = _loginFromCredentialStore(onProgress: onProgress);
    _inFlightLogin = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightLogin, future)) {
        _inFlightLogin = null;
      }
    }
  }

  /// Explicitly logs in with [username] and [password].
  Future<AuthLoginResult> loginWithCredentials(
    String username,
    String password, {
    bool saveCredentials = true,
    void Function(String message)? onProgress,
  }) async {
    if (_inFlightLogin != null) {
      await _inFlightLogin!.catchError((_) => AuthLoginResult(cookieJar: cookieJar));
    }

    final future = _performLogin(
      username,
      password,
      saveCredentials: saveCredentials,
      onProgress: onProgress,
    );
    _inFlightLogin = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightLogin, future)) {
        _inFlightLogin = null;
      }
    }
  }

  /// Executes [action] with [httpClient], automatically performing a single
  /// forced singleflight re-login and retry if [SessionExpiredException] is
  /// thrown.
  Future<T> runWithSession<T>(
    Future<T> Function(CampusHttpClient client) action, {
    bool retryOnSessionExpired = true,
  }) async {
    await ensureAuthenticated();
    try {
      final result = await action(httpClient);
      await persistCookies();
      return result;
    } on SessionExpiredException {
      if (!retryOnSessionExpired) rethrow;
      _logger?.call(
        CampusLogLevel.info,
        'Session expired during request; forcing singleflight re-login',
      );
      await ensureAuthenticated(force: true);
      final result = await action(httpClient);
      await persistCookies();
      return result;
    }
  }

  /// Ensures a CAS-backed subsystem session (e.g. XGXT, Repairs) is
  /// established, deduplicating concurrent ticket exchanges per [expectedHost].
  Future<void> ensureSubsystemSession({
    required Uri serviceUri,
    required String expectedHost,
    String? sessionCookieName,
    List<String> upgradeInsecureHosts = const [],
    Uri? referer,
    int maxHops = 10,
    bool force = false,
  }) async {
    if (!force &&
        sessionCookieName != null &&
        cookieJar.hasCookie(expectedHost, sessionCookieName)) {
      return;
    }

    final existing = _inFlightSubsystems[expectedHost];
    if (existing != null) {
      return existing;
    }

    final future = _exchangeSubsystemInternal(
      serviceUri: serviceUri,
      expectedHost: expectedHost,
      sessionCookieName: sessionCookieName,
      upgradeInsecureHosts: upgradeInsecureHosts,
      referer: referer,
      maxHops: maxHops,
    );
    _inFlightSubsystems[expectedHost] = future;
    try {
      await future;
    } finally {
      if (identical(_inFlightSubsystems[expectedHost], future)) {
        _inFlightSubsystems.remove(expectedHost);
      }
    }
  }

  /// Returns a valid YDJWXT OAuth token, using a cached token if still valid
  /// (with a 5-minute expiry buffer) or acquiring a fresh one via singleflight.
  Future<String> getYdjwxtToken({
    bool forceRefresh = false,
    Uri? oauthUri,
  }) async {
    if (!forceRefresh &&
        _ydjwxtToken != null &&
        _isYdjwxtTokenValid(_ydjwxtToken!)) {
      return _ydjwxtToken!;
    }

    if (_inFlightYdjwxtToken != null) {
      return _inFlightYdjwxtToken!;
    }

    final future = _fetchYdjwxtTokenInternal(oauthUri: oauthUri);
    _inFlightYdjwxtToken = future;
    try {
      return await future;
    } finally {
      if (identical(_inFlightYdjwxtToken, future)) {
        _inFlightYdjwxtToken = null;
      }
    }
  }

  /// Persists current cookies into [KeyValueStore] if configured.
  Future<void> persistCookies() async {
    final store = _keyValueStore;
    if (store == null || cookieJar.isEmpty) return;
    await store.setString(cookieStorageKey, cookieJar.toJsonString());
  }

  /// Clears in-memory and persisted session state (and optionally credentials).
  Future<void> clearSession({bool clearCredentials = false}) async {
    _generation++;
    cookieJar.clear();
    _identity = null;
    _sessionAcquiredAt = null;
    _ydjwxtToken = null;
    _ydjwxtTokenExpiry = null;
    _inFlightSubsystems.clear();
    final kvStore = _keyValueStore;
    if (kvStore != null) {
      await kvStore.remove(cookieStorageKey);
    }
    final credStore = _credentialStore;
    if (clearCredentials && credStore != null) {
      await credStore.clearCredentials();
    }
  }

  Future<AuthLoginResult> _loginFromCredentialStore({
    void Function(String message)? onProgress,
  }) async {
    final creds = await _credentialStore?.readCredentials();
    if (creds == null || !creds.isValid) {
      throw const AuthorizationException(
        '缺少登录凭据，请先登录',
        'missing_credentials',
      );
    }
    return _performLogin(
      creds.username,
      creds.password,
      saveCredentials: false,
      onProgress: onProgress,
    );
  }

  Future<AuthLoginResult> _performLogin(
    String username,
    String password, {
    required bool saveCredentials,
    void Function(String message)? onProgress,
  }) async {
    final gen = _generation;
    final result = await _authGateway.login(
      username,
      password,
      targetJar: cookieJar,
      onProgress: onProgress,
    );

    if (gen != _generation) {
      throw const SessionExpiredException('登录过程中会话已被重置');
    }

    _identity = result.identity;
    _sessionAcquiredAt = DateTime.now();
    _ydjwxtToken = null;
    _ydjwxtTokenExpiry = null;

    final credStore = _credentialStore;
    if (saveCredentials && credStore != null) {
      await credStore.saveCredentials(
        CampusCredentials(username: username.trim(), password: password),
      );
    }
    await persistCookies();
    return result;
  }

  Future<void> _exchangeSubsystemInternal({
    required Uri serviceUri,
    required String expectedHost,
    String? sessionCookieName,
    required List<String> upgradeInsecureHosts,
    Uri? referer,
    required int maxHops,
  }) async {
    await ensureAuthenticated();
    try {
      await _authGateway.exchangeCasTicket(
        httpClient,
        serviceUri: serviceUri,
        expectedHost: expectedHost,
        sessionCookieName: sessionCookieName,
        upgradeInsecureHosts: upgradeInsecureHosts,
        referer: referer,
        maxHops: maxHops,
      );
    } on SessionExpiredException {
      _logger?.call(
        CampusLogLevel.info,
        'SSO ticket expired for $expectedHost; re-authenticating',
      );
      await ensureAuthenticated(force: true);
      await _authGateway.exchangeCasTicket(
        httpClient,
        serviceUri: serviceUri,
        expectedHost: expectedHost,
        sessionCookieName: sessionCookieName,
        upgradeInsecureHosts: upgradeInsecureHosts,
        referer: referer,
        maxHops: maxHops,
      );
    }
    await persistCookies();
  }

  Future<String> _fetchYdjwxtTokenInternal({Uri? oauthUri}) async {
    final gen = _generation;
    await ensureAuthenticated();
    String token;
    try {
      token = await _authGateway.fetchYdjwxtToken(
        httpClient,
        oauthUri: oauthUri,
      );
    } on SessionExpiredException {
      await ensureAuthenticated(force: true);
      token = await _authGateway.fetchYdjwxtToken(
        httpClient,
        oauthUri: oauthUri,
      );
    }

    if (gen != _generation) {
      throw const SessionExpiredException('会话已被重置，丢弃过期 Token');
    }

    _ydjwxtToken = token;
    _ydjwxtTokenExpiry =
        extractJwtExpiry(token) ?? DateTime.now().add(const Duration(hours: 3));
    await persistCookies();
    return token;
  }

  Future<bool> _restoreCookiesFromStore() async {
    try {
      final raw = await _keyValueStore?.getString(cookieStorageKey);
      if (raw == null || raw.isEmpty) return false;
      final restored = CampusCookieJar.fromJsonString(raw);
      if (restored.isEmpty) return false;
      cookieJar.clear();
      cookieJar.setCookies(restored.allCookies);
      _sessionAcquiredAt = DateTime.now();
      return true;
    } catch (e) {
      _logger?.call(
        CampusLogLevel.warning,
        'Failed to restore cookies from KeyValueStore: $e',
      );
      return false;
    }
  }

  bool _isYdjwxtTokenValid(String token) {
    if (token.isEmpty) return false;
    final expiry = _ydjwxtTokenExpiry;
    if (expiry == null) return true;
    return DateTime.now().isBefore(expiry.subtract(const Duration(minutes: 5)));
  }

  /// Extracts the `exp` claim from a JWT token, if present.
  static DateTime? extractJwtExpiry(String token) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return null;
      final normalized = base64Url.normalize(parts[1]);
      final payloadJson = utf8.decode(base64Url.decode(normalized));
      final payload = jsonDecode(payloadJson);
      if (payload is Map && payload['exp'] is int) {
        final exp = payload['exp'] as int;
        return exp > 1000000000000
            ? DateTime.fromMillisecondsSinceEpoch(exp)
            : DateTime.fromMillisecondsSinceEpoch(exp * 1000);
      }
    } catch (_) {
      // Non-JWT or malformed payload falls back to default TTL.
    }
    return null;
  }
}
