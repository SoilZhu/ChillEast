import 'dart:async';
import 'dart:convert';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:test/test.dart';

class _FakeAuthGateway implements AuthGateway {
  int loginCount = 0;
  int exchangeCount = 0;
  int ydjwxtCount = 0;
  bool failExchangeOnce = false;
  String nextYdjwxtToken = _buildJwt(
    DateTime.now().add(const Duration(hours: 2)),
  );

  static String _buildJwt(DateTime exp) {
    final header = base64Url.encode(utf8.encode('{"alg":"HS256"}'));
    final payload = base64Url.encode(
      utf8.encode(jsonEncode({'exp': exp.millisecondsSinceEpoch ~/ 1000})),
    );
    return '$header.$payload.sig';
  }

  @override
  Future<AuthLoginResult> login(
    String username,
    String password, {
    CampusCookieJar? targetJar,
    void Function(String message)? onProgress,
  }) async {
    loginCount++;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    final jar = targetJar ?? CampusCookieJar();
    jar.setCookies([
      CampusCookie(
        name: 'TGC',
        value: 'tgc-$loginCount',
        domain: 'sso.hunau.edu.cn',
        path: '/cas',
        hostOnly: true,
      ),
    ]);
    return AuthLoginResult(
      cookieJar: jar,
      identity: PortalIdentity(username: username, realName: '测试用户'),
    );
  }

  @override
  Future<bool> verifySsoSession(CampusHttpClient client) async =>
      client.cookieJar.hasCookie('sso.hunau.edu.cn', 'TGC');

  @override
  Future<void> exchangeCasTicket(
    CampusHttpClient client, {
    required Uri serviceUri,
    required String expectedHost,
    String? sessionCookieName,
    List<String> upgradeInsecureHosts = const [],
    Uri? referer,
    int maxHops = 10,
  }) async {
    exchangeCount++;
    await Future<void>.delayed(const Duration(milliseconds: 10));
    if (failExchangeOnce) {
      failExchangeOnce = false;
      throw const SessionExpiredException('TGC expired');
    }
    if (sessionCookieName != null) {
      client.cookieJar.setCookies([
        CampusCookie(
          name: sessionCookieName,
          value: 'sub-$exchangeCount',
          domain: expectedHost,
          path: '/',
          hostOnly: true,
        ),
      ]);
    }
  }

  @override
  Future<String> fetchYdjwxtToken(
    CampusHttpClient client, {
    Uri? oauthUri,
  }) async {
    ydjwxtCount++;
    await Future<void>.delayed(const Duration(milliseconds: 10));
    return nextYdjwxtToken;
  }
}

void main() {
  group('CampusSessionManager', () {
    test('deduplicates concurrent ensureAuthenticated calls (singleflight)',
        () async {
      final gateway = _FakeAuthGateway();
      final credStore = InMemoryCredentialStore(
        const CampusCredentials(username: '20230001', password: 'pw'),
      );
      final kvStore = InMemoryKeyValueStore();
      final manager = CampusSessionManager(
        authGateway: gateway,
        credentialStore: credStore,
        keyValueStore: kvStore,
      );

      final results = await Future.wait(
        List.generate(5, (_) => manager.ensureAuthenticated()),
      );

      expect(gateway.loginCount, 1);
      expect(results, hasLength(5));
      expect(manager.hasActiveCookies, isTrue);
      expect(
        await kvStore.getString(CampusSessionManager.defaultCookieStorageKey),
        isNotNull,
      );
    });

    test('runWithSession retries once after singleflight re-login', () async {
      final gateway = _FakeAuthGateway();
      final credStore = InMemoryCredentialStore(
        const CampusCredentials(username: '20230001', password: 'pw'),
      );
      final manager = CampusSessionManager(
        authGateway: gateway,
        credentialStore: credStore,
      );

      var attempts = 0;
      final value = await manager.runWithSession((client) async {
        attempts++;
        if (attempts == 1) {
          throw const SessionExpiredException('stale');
        }
        return client.cookieJar.getCookie('sso.hunau.edu.cn', 'TGC')?.value;
      });

      expect(attempts, 2);
      expect(gateway.loginCount, 2);
      expect(value, 'tgc-2');
    });

    test('ensureSubsystemSession deduplicates and recovers from expired TGC',
        () async {
      final gateway = _FakeAuthGateway()..failExchangeOnce = true;
      final credStore = InMemoryCredentialStore(
        const CampusCredentials(username: '20230001', password: 'pw'),
      );
      final manager = CampusSessionManager(
        authGateway: gateway,
        credentialStore: credStore,
      );

      await manager.ensureSubsystemSession(
        serviceUri: Uri.parse(CampusEndpoints.xgxtCasUrl),
        expectedHost: 'xgxt.hunau.edu.cn',
        sessionCookieName: 'JSESSIONID',
      );

      expect(gateway.loginCount, 2);
      expect(gateway.exchangeCount, 2);
      expect(
        manager.cookieJar.hasCookie('xgxt.hunau.edu.cn', 'JSESSIONID'),
        isTrue,
      );

      // Subsequent call uses existing subsystem cookie without exchange.
      await manager.ensureSubsystemSession(
        serviceUri: Uri.parse(CampusEndpoints.xgxtCasUrl),
        expectedHost: 'xgxt.hunau.edu.cn',
        sessionCookieName: 'JSESSIONID',
      );
      expect(gateway.exchangeCount, 2);
    });

    test('getYdjwxtToken caches valid JWT and refreshes on forceRefresh',
        () async {
      final gateway = _FakeAuthGateway();
      final credStore = InMemoryCredentialStore(
        const CampusCredentials(username: '20230001', password: 'pw'),
      );
      final manager = CampusSessionManager(
        authGateway: gateway,
        credentialStore: credStore,
      );

      final tokens = await Future.wait([
        manager.getYdjwxtToken(),
        manager.getYdjwxtToken(),
        manager.getYdjwxtToken(),
      ]);
      expect(gateway.ydjwxtCount, 1);
      expect(tokens.toSet(), hasLength(1));

      final cached = await manager.getYdjwxtToken();
      expect(cached, tokens.first);
      expect(gateway.ydjwxtCount, 1);

      gateway.nextYdjwxtToken = _FakeAuthGateway._buildJwt(
        DateTime.now().add(const Duration(hours: 3)),
      );
      final refreshed = await manager.getYdjwxtToken(forceRefresh: true);
      expect(gateway.ydjwxtCount, 2);
      expect(refreshed, gateway.nextYdjwxtToken);
    });

    test('restores cookies from KeyValueStore and clears on logout', () async {
      final gateway = _FakeAuthGateway();
      final credStore = InMemoryCredentialStore(
        const CampusCredentials(username: '20230001', password: 'pw'),
      );
      final kvStore = InMemoryKeyValueStore();

      final manager1 = CampusSessionManager(
        authGateway: gateway,
        credentialStore: credStore,
        keyValueStore: kvStore,
      );
      await manager1.ensureAuthenticated();
      expect(gateway.loginCount, 1);

      final manager2 = CampusSessionManager(
        authGateway: gateway,
        credentialStore: credStore,
        keyValueStore: kvStore,
      );
      await manager2.ensureAuthenticated();
      // Restored from KeyValueStore without triggering a second login.
      expect(gateway.loginCount, 1);
      expect(manager2.cookieJar.hasCookie('sso.hunau.edu.cn', 'TGC'), isTrue);

      await manager2.clearSession(clearCredentials: true);
      expect(manager2.hasActiveCookies, isFalse);
      expect(await credStore.readCredentials(), isNull);
      expect(
        await kvStore.getString(CampusSessionManager.defaultCookieStorageKey),
        isNull,
      );
    });
  });
}
