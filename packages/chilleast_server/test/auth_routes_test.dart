import 'dart:convert';
import 'dart:io';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:chilleast_server/chilleast_server.dart';
import 'package:http/http.dart' as http;
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:test/test.dart';

class _FakeAuthGateway implements AuthGateway {
  bool shouldFailLogin = false;

  @override
  Future<AuthLoginResult> login(
    String username,
    String password, {
    CampusCookieJar? targetJar,
    void Function(String message)? onProgress,
  }) async {
    if (shouldFailLogin) {
      throw const AuthException('账号或密码错误', '9052');
    }
    final jar = targetJar ?? CampusCookieJar();
    jar.setCookies([
      const CampusCookie(
        name: 'CASTGC',
        value: 'tgc-fake',
        domain: 'sso.hunau.edu.cn',
        path: '/',
        hostOnly: true,
      ),
    ]);
    return AuthLoginResult(
      cookieJar: jar,
      identity: PortalIdentity(
        username: username,
        realName: '测试同学',
        userId: 'uid-123',
      ),
    );
  }

  @override
  Future<bool> verifySsoSession(CampusHttpClient client) async => true;

  @override
  Future<void> exchangeCasTicket(
    CampusHttpClient client, {
    required Uri serviceUri,
    required String expectedHost,
    String? sessionCookieName,
    List<String> upgradeInsecureHosts = const [],
    Uri? referer,
    int maxHops = 10,
  }) async {}

  @override
  Future<String> fetchYdjwxtToken(
    CampusHttpClient client, {
    Uri? oauthUri,
  }) async =>
      'fake-ydjwxt-token';
}

void main() {
  group('/api/auth/* routes', () {
    late HttpServer server;
    late Uri baseUri;
    late _FakeAuthGateway fakeAuthGateway;
    late InMemoryCredentialStore credentialStore;
    late CampusSessionManager sessionManager;

    setUp(() async {
      fakeAuthGateway = _FakeAuthGateway();
      credentialStore = InMemoryCredentialStore();
      sessionManager = CampusSessionManager(
        authGateway: fakeAuthGateway,
        credentialStore: credentialStore,
      );
      final handler = createCampusServerHandler(
        electricityGateway: MockElectricityGateway(),
        sessionManager: sessionManager,
      );
      server = await shelf_io.serve(handler, '127.0.0.1', 0);
      baseUri = Uri.parse('http://127.0.0.1:${server.port}');
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('POST /api/auth/login validates body and returns student envelope',
        () async {
      final badBody = await http.post(
        baseUri.resolve('/api/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: 'not-json',
      );
      expect(badBody.statusCode, 400);
      expect(
        ((jsonDecode(badBody.body) as Map)['error'] as Map)['code'],
        'invalid_json',
      );

      final missingCreds = await http.post(
        baseUri.resolve('/api/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'oaId': '20230001'}),
      );
      expect(missingCreds.statusCode, 400);
      expect(
        ((jsonDecode(missingCreds.body) as Map)['error'] as Map)['code'],
        'missing_credentials',
      );

      fakeAuthGateway.shouldFailLogin = true;
      final failedLogin = await http.post(
        baseUri.resolve('/api/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'oaId': '20230001', 'oaKey': 'wrong'}),
      );
      expect(failedLogin.statusCode, 401);
      expect(
        ((jsonDecode(failedLogin.body) as Map)['error'] as Map)['code'],
        '9052',
      );

      fakeAuthGateway.shouldFailLogin = false;
      final okLogin = await http.post(
        baseUri.resolve('/api/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'oaId': '20230001', 'oaKey': 'secret'}),
      );
      expect(okLogin.statusCode, 200);
      final okJson = jsonDecode(okLogin.body) as Map<String, dynamic>;
      expect(okJson['ok'], isTrue);
      expect(okJson['message'], '登录成功');
      final student =
          (okJson['data'] as Map<String, dynamic>)['student'] as Map;
      expect(student['username'], '20230001');
      expect(student['realName'], '测试同学');
      expect(student['userId'], 'uid-123');
    });

    test('GET /api/auth/profile and POST /api/auth/logout lifecycle', () async {
      // Before login -> 403 missing_credentials
      final unauthProfile =
          await http.get(baseUri.resolve('/api/auth/profile'));
      expect(unauthProfile.statusCode, 403);

      // Login
      await http.post(
        baseUri.resolve('/api/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'oaId': '20230001', 'oaKey': 'secret'}),
      );

      // Profile
      final profileRes = await http.get(baseUri.resolve('/api/auth/profile'));
      expect(profileRes.statusCode, 200);
      final profileData = (jsonDecode(profileRes.body)
          as Map<String, dynamic>)['data'] as Map<String, dynamic>;
      expect(profileData['username'], '20230001');
      expect(profileData['realName'], '测试同学');

      // Logout
      final logoutRes = await http.post(baseUri.resolve('/api/auth/logout'));
      expect(logoutRes.statusCode, 200);
      final logoutBody = jsonDecode(logoutRes.body) as Map<String, dynamic>;
      expect(logoutBody['ok'], isTrue);
      expect(sessionManager.hasActiveCookies, isFalse);
    });
  });
}
