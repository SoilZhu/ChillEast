import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:meta/meta.dart';

import '../contracts/campus_exception.dart';
import 'campus_cookie_jar.dart';
import 'campus_endpoints.dart';
import 'campus_http_client.dart';
import 'cims_login.dart';
import 'portal_identity.dart';

/// Result of a full CIMS/CAS + Portal login attempt.
@immutable
class AuthLoginResult {
  const AuthLoginResult({
    required this.cookieJar,
    this.identity,
    this.requestCount = 0,
    this.elapsed = Duration.zero,
  });

  final CampusCookieJar cookieJar;
  final PortalIdentity? identity;
  final int requestCount;
  final Duration elapsed;
}

/// Pure-Dart authentication gateway contract for CIMS/CAS login, SSO session
/// verification, CAS service-ticket exchange, and YDJWXT OAuth token retrieval.
abstract interface class AuthGateway {
  /// Authenticates against SSO/CIMS and authorizes the fusion portal.
  ///
  /// If [targetJar] is provided, the resulting session cookies are written into
  /// it; otherwise a new [CampusCookieJar] is created and returned.
  Future<AuthLoginResult> login(
    String username,
    String password, {
    CampusCookieJar? targetJar,
    void Function(String message)? onProgress,
  });

  /// Verifies whether the SSO session in [client] is still active.
  Future<bool> verifySsoSession(CampusHttpClient client);

  /// Exchanges an active SSO session (TGC) for a subsystem local session via
  /// CAS service ticket, following redirects hop-by-hop.
  Future<void> exchangeCasTicket(
    CampusHttpClient client, {
    required Uri serviceUri,
    required String expectedHost,
    String? sessionCookieName,
    List<String> upgradeInsecureHosts = const [],
    Uri? referer,
    int maxHops = 10,
  });

  /// Obtains a YDJWXT OAuth token using the Chaoxing session cookies in [client].
  Future<String> fetchYdjwxtToken(
    CampusHttpClient client, {
    Uri? oauthUri,
  });
}

/// Pure-Dart HUNAU CIMS/CAS & subsystem [AuthGateway] implementation.
class HunauAuthGateway implements AuthGateway {
  HunauAuthGateway({
    CampusHttpClient Function(CampusCookieJar jar)? clientFactory,
    this.directPortal = true,
    this.ssoBaseUrl = CampusEndpoints.ssoBaseUrl,
    this.portalBaseUrl = CampusEndpoints.portalBaseUrl,
  }) : _clientFactory = clientFactory ?? _defaultClientFactory;

  final CampusHttpClient Function(CampusCookieJar jar) _clientFactory;
  final bool directPortal;
  final String ssoBaseUrl;
  final String portalBaseUrl;

  static CampusHttpClient _defaultClientFactory(CampusCookieJar jar) =>
      CampusHttpClient(cookieJar: jar);

  Uri get _ssoLoginUri => Uri.parse('$ssoBaseUrl/cas/login');
  Uri get _ssoUserInfoUri =>
      Uri.parse('$ssoBaseUrl/portal/user/fetchCurrentUserInfo');
  Uri get _ssoMainPageUri => Uri.parse('$ssoBaseUrl/portal/main.html');
  Uri get _ssoPortalLoginUri => _ssoLoginUri.replace(
        queryParameters: {'service': '$ssoBaseUrl/portal/auth/casLogin'},
      );
  Uri get _fusionLoginUri => _ssoLoginUri.replace(
        queryParameters: {'service': '$portalBaseUrl/login'},
      );

  @override
  Future<AuthLoginResult> login(
    String username,
    String password, {
    CampusCookieJar? targetJar,
    void Function(String message)? onProgress,
  }) async {
    final trimmedUser = username.trim();
    if (trimmedUser.isEmpty || password.isEmpty) {
      throw const AuthException('账号和密码不能为空', 'missing_credentials');
    }

    // Always use an isolated temporary jar during the login handshake so a
    // failed attempt never corrupts an existing jar.
    final attemptJar = CampusCookieJar();
    final client = _clientFactory(attemptJar);
    final clock = Stopwatch()..start();
    var requestCount = 0;
    var stage = '初始化 SSO';

    void progress(String nextStage) {
      stage = nextStage;
      onProgress?.call('HTTP 登录：$nextStage');
    }

    String safeOrigin(Uri u) =>
        '${u.scheme}://${u.host}${u.hasPort ? ':${u.port}' : ''}';

    Future<CampusHttpResponse> ssoGet(
      Uri uri, {
      Uri? referer,
      bool ajax = false,
      bool followRedirects = true,
      bool allowPortalRedirects = false,
    }) async {
      try {
        final response = await client.request(
          'GET',
          uri,
          referer: referer,
          followRedirects: followRedirects,
          maxRedirects: 12,
          headers: {
            if (ajax) 'X-Requested-With': 'XMLHttpRequest',
            'Accept': ajax
                ? 'application/json'
                : 'text/html,application/json;q=0.9,*/*;q=0.8',
          },
          guard: (u) => _isTrustedUri(u, allowPortalRedirects),
          upgradeInsecureHosts: allowPortalRedirects
              ? [
                  Uri.parse(portalBaseUrl).host,
                  CampusEndpoints.chaoxingPassportHost,
                  CampusEndpoints.chaoxingPassportApiHost,
                ]
              : const [],
          onInsecureUpgrade: (u) =>
              onProgress?.call('HTTP 登录：将已信任门户跳转升级为 HTTPS（${u.host}）'),
          onHopStart: (m, u) =>
              onProgress?.call('HTTP 登录[$stage] $m ${safeOrigin(u)} 开始请求'),
          onHopComplete: (m, u, status) => onProgress?.call(
              'HTTP 登录[$stage] $m ${safeOrigin(u)} → HTTP $status, elapsedMs=${clock.elapsedMilliseconds}'),
        );
        requestCount += response.hops.length;
        return response;
      } on NetworkFailureException catch (e) {
        final cause = e.cause;
        final dioInfo = cause is DioException ? 'Dio=${cause.type.name}, ' : '';
        onProgress?.call(
          'HTTP 登录[$stage] 网络失败：${e.message} [${dioInfo}code=${e.code}]',
        );
        throw AuthException('$stage：${e.message}，未自动重试', e.code, e);
      }
    }

    Future<CampusHttpResponse> ssoPostForm(
      Uri uri,
      Object fields, {
      Uri? referer,
      bool ajax = false,
      bool followRedirects = true,
    }) async {
      try {
        final response = await client.postForm(
          uri,
          fields,
          referer: referer,
          followRedirects: followRedirects,
          maxRedirects: 12,
          headers: {
            'Origin': ssoBaseUrl,
            if (ajax) 'X-Requested-With': 'XMLHttpRequest',
            'Accept': ajax
                ? 'application/json'
                : 'text/html,application/json;q=0.9,*/*;q=0.8',
          },
          guard: (u) => _isTrustedUri(u, false),
          onHopStart: (m, u) =>
              onProgress?.call('HTTP 登录[$stage] $m ${safeOrigin(u)} 开始请求'),
          onHopComplete: (m, u, status) => onProgress?.call(
              'HTTP 登录[$stage] $m ${safeOrigin(u)} → HTTP $status, elapsedMs=${clock.elapsedMilliseconds}'),
        );
        requestCount += response.hops.length;
        return response;
      } on NetworkFailureException catch (e) {
        final cause = e.cause;
        final dioInfo = cause is DioException ? 'Dio=${cause.type.name}, ' : '';
        onProgress?.call(
          'HTTP 登录[$stage] 网络失败：${e.message} [${dioInfo}code=${e.code}]',
        );
        throw AuthException('$stage：${e.message}，未自动重试', e.code, e);
      }
    }

    try {
      progress('初始化 SSO');
      final page = await ssoGet(
        directPortal ? _fusionLoginUri : _ssoPortalLoginUri,
      );
      final state = CimsLoginBootstrap.parse(
        page.body,
        page.finalUri,
        ssoBaseUrl: ssoBaseUrl,
      );

      final iframe = await ssoGet(state.iframeUri, referer: state.parentUri);
      if (iframe.finalUri.path != state.iframeUri.path) {
        throw const AuthException(
          '认证 iframe 出现非预期跳转',
          'cims_iframe_redirected',
        );
      }

      final initial = _successfulApi(
        await ssoGet(
          state.authBase.resolve('api/verify/getqrcode').replace(
            queryParameters: {
              'type': '0',
              'sign': state.sign,
              'username': '',
              'urlCode': state.appUrl,
            },
          ),
          referer: state.iframeUri,
          ajax: true,
          followRedirects: false,
        ),
      );
      if ('${initial['token'] ?? ''}'.isEmpty) {
        throw const AuthException('认证初始化响应缺少 token', 'cims_missing_token');
      }
      final policy = '${initial['policy']}';
      final authTypes = '${initial['authtypes']}'.split(',');
      if (!['0', '1'].contains(policy) || !authTypes.contains('8')) {
        throw const AuthException(
          '本次策略不允许普通密码登录或需要组合认证，请使用官方页面',
          'cims_policy_rejected',
        );
      }

      progress('获取一次性密码 token 和公钥');
      final issued = _successfulApi(
        await ssoPostForm(
          state.authBase.resolve('api/verify/othertype'),
          {
            'sign': state.sign,
            'username': trimmedUser,
            'type': '8',
            'appUrl': state.appUrl,
          },
          referer: state.iframeUri,
          ajax: true,
          followRedirects: false,
        ),
      )['response_body'];
      if (issued is! Map ||
          !['token', 'publicKey', 'encryptor'].every((key) =>
              issued[key] is String && (issued[key] as String).isNotEmpty)) {
        throw const AuthException(
          '认证响应缺少 token、公钥或加密配置',
          'cims_missing_key_material',
        );
      }

      final token = issued['token'] as String;
      final encrypted = encryptCimsPassword(
        issued['publicKey'] as String,
        issued['encryptor'] as String,
        password,
        token,
      );

      progress('校验加密密码');
      final checked = _successfulApi(
        await ssoPostForm(
          state.authBase.resolve('api/verify/checkAuthcode'),
          {
            'sign': state.sign,
            'token': token,
            'authcode': encrypted,
            'type': '8',
            'username': trimmedUser,
            'vericode': '',
            'verificationcode': '',
            'uuid': '',
            'appUrl': state.appUrl,
          },
          referer: state.iframeUri,
          ajax: true,
          followRedirects: false,
        ),
      )['response_body'];

      final signed = checked is Map ? checked['usersign'] : null;
      if (signed is! String ||
          !RegExp(r'^[A-Z]{4}\|[A-Za-z0-9+/]+=*\|[A-Za-z0-9+/]+=*$')
              .hasMatch(signed)) {
        throw const AuthException(
          '认证接口没有返回有效的 usersign',
          'cims_invalid_usersign',
        );
      }

      final fields = state.fields
          .where((e) => e.key != state.signatureField)
          .toList()
        ..add(MapEntry(state.signatureField, '$signed:${state.appSignature}'));

      progress('提交 CAS 签名');
      late final CampusHttpResponse portal;
      if (directPortal) {
        final submitted = await ssoPostForm(
          state.postUri,
          fields,
          referer: state.parentUri,
          followRedirects: false,
        );
        if (submitted.statusCode == 307 || submitted.statusCode == 308) {
          throw const AuthException(
            '认证请求要求重复提交，已停止以避免重复认证',
            'redirect_resubmit_blocked',
          );
        }
        final location = submitted.headerValue('location');
        if (![301, 302, 303].contains(submitted.statusCode) ||
            location == null ||
            location.isEmpty) {
          throw const AuthException(
            'CAS 未返回有效的门户跳转，未重试认证',
            'cas_missing_portal_redirect',
          );
        }
        progress('直达融合门户授权');
        portal = await ssoGet(
          state.postUri.resolve(location),
          allowPortalRedirects: true,
        );
      } else {
        await ssoPostForm(state.postUri, fields, referer: state.parentUri);
        progress('验证 SSO 用户信息');
        await _verifySso(ssoGet);
        progress('SSO 验证通过，授权融合门户');
        portal = await ssoGet(_fusionLoginUri, allowPortalRedirects: true);
      }

      final portalHost = Uri.parse(portalBaseUrl).host;
      if (portal.statusCode != 200 ||
          portal.finalUri.host != portalHost ||
          portal.finalUri.path == '/login' ||
          portal.finalUri.path.contains('/cas/login') ||
          portal.body.contains('CIMS.init') ||
          RegExp(r'''<input\b[^>]*type\s*=\s*["']?password''',
                  caseSensitive: false)
              .hasMatch(portal.body)) {
        throw const AuthException(
          'SSO 认证成功，但融合门户授权未完成，请重新登录',
          'portal_auth_incomplete',
        );
      }

      final profile = PortalIdentity.parse(portal.body);
      if (profile != null && profile.username != trimmedUser) {
        throw const AuthException(
          '门户返回的账号与本次登录账号不一致，已停止登录',
          'portal_identity_mismatch',
        );
      }
      if (directPortal && profile == null) {
        progress('门户资料结构未识别，使用 SSO 校验');
        await ssoGet(_ssoPortalLoginUri);
        await _verifySso(ssoGet);
      } else if (directPortal) {
        progress('门户身份校验通过');
      }
      progress('融合门户授权完成');

      if (targetJar != null) {
        targetJar.clear();
        targetJar.setCookies(attemptJar.allCookies);
      }

      clock.stop();
      onProgress?.call(
        'HTTP 登录完成：requests=$requestCount, totalMs=${clock.elapsedMilliseconds}',
      );
      return AuthLoginResult(
        cookieJar: targetJar ?? attemptJar,
        identity: profile,
        requestCount: requestCount,
        elapsed: clock.elapsed,
      );
    } on FormatException catch (e, st) {
      throw AuthException('登录响应格式异常，未自动重试', 'format_error', e, st);
    } finally {
      // Only close if we created an internal client; caller-provided factories
      // may share a Dio adapter across calls.
    }
  }

  @override
  Future<bool> verifySsoSession(CampusHttpClient client) async {
    try {
      final response = await client.get(
        _ssoUserInfoUri,
        referer: _ssoMainPageUri,
        followRedirects: false,
        headers: const {'Accept': 'application/json'},
      );
      if (response.statusCode != 200 || response.finalUri != _ssoUserInfoUri) {
        return false;
      }
      final parsed = jsonDecode(response.body);
      return parsed is Map &&
          parsed['ok'] == true &&
          parsed['data'] is Map &&
          _hasUserId(parsed['data']['userId']);
    } catch (_) {
      return false;
    }
  }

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
    final ssoResponse = await client.get(
      _ssoLoginUri.replace(
        queryParameters: {'service': serviceUri.toString()},
      ),
      followRedirects: false,
      headers: const {
        'Accept':
            'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      },
    );

    if (ssoResponse.statusCode == 200) {
      throw const SessionExpiredException('统一认证已过期，请重新登录');
    }
    if (!CampusHttpClient.isRedirectStatus(ssoResponse.statusCode)) {
      throw NetworkFailureException(
        '无法获取 Service Ticket（HTTP ${ssoResponse.statusCode}）',
        'cas_ticket_http_${ssoResponse.statusCode}',
      );
    }

    final location = ssoResponse.headerValue('location');
    if (location == null || location.isEmpty) {
      throw const SessionExpiredException('无法获取 Service Ticket，可能登录已过期');
    }
    final ticket = _ssoLoginUri.resolve(location).queryParameters['ticket'];
    if (ticket == null || ticket.isEmpty) {
      throw const SessionExpiredException('无法获取 Service Ticket，可能登录已过期');
    }

    final ticketUri = serviceUri.replace(
      queryParameters: {
        ...serviceUri.queryParameters,
        'ticket': ticket,
      },
    );

    final result = await client.get(
      ticketUri,
      followRedirects: true,
      maxRedirects: maxHops,
      referer: referer,
      upgradeInsecureHosts: upgradeInsecureHosts,
      headers: const {
        'Accept':
            'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      },
    );

    if (result.finalUri.host.toLowerCase() != expectedHost.toLowerCase()) {
      throw SessionExpiredException(
        'CAS 验证失败: 最终落点不在 $expectedHost (${result.finalUri.host})',
      );
    }
    if (result.body.contains('<html') && result.body.contains('cas/login')) {
      throw const SessionExpiredException('CAS 验证失败: 会话未建立');
    }

    if (sessionCookieName != null &&
        !client.cookieJar.hasCookie(expectedHost, sessionCookieName)) {
      throw SessionExpiredException(
        '子系统会话建立失败（缺少 $sessionCookieName）',
      );
    }
  }

  @override
  Future<String> fetchYdjwxtToken(
    CampusHttpClient client, {
    Uri? oauthUri,
  }) async {
    final startUri = oauthUri ?? Uri.parse(CampusEndpoints.ydjwxtOAuthUrl);
    var currentUri = startUri;
    Uri? referer;

    for (var step = 0; step < 12; step++) {
      final response = await client.get(
        currentUri,
        followRedirects: false,
        referer: referer,
        headers: const {
          'User-Agent': CampusEndpoints.chaoxingUserAgent,
          'Accept':
              'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        },
      );

      final fromCurrent = _extractTokenFromUri(currentUri);
      if (fromCurrent != null) return fromCurrent;

      if (CampusHttpClient.isRedirectStatus(response.statusCode)) {
        final location = response.headerValue('location');
        if (location == null || location.isEmpty) break;
        final nextUri = currentUri.resolve(location);
        final fromLocation = _extractTokenFromUri(nextUri);
        if (fromLocation != null) return fromLocation;
        referer = currentUri;
        currentUri = nextUri;
        continue;
      }

      if (response.statusCode == 200) {
        final fromBody = _extractTokenFromBody(response.body);
        if (fromBody != null) return fromBody;
      }
      break;
    }

    throw const SessionExpiredException('未能从超星 OAuth 获取移动教务 Token，请重新登录');
  }

  static String? _extractTokenFromUri(Uri uri) {
    final direct = uri.queryParameters['token'];
    if (direct != null && direct.isNotEmpty) return direct;
    if (uri.fragment.isNotEmpty) {
      final qIndex = uri.fragment.indexOf('?');
      if (qIndex >= 0) {
        final fragQuery = Uri.splitQueryString(uri.fragment.substring(qIndex + 1));
        final fragToken = fragQuery['token'];
        if (fragToken != null && fragToken.isNotEmpty) return fragToken;
      }
    }
    return null;
  }

  static String? _extractTokenFromBody(String body) {
    if (body.isEmpty) return null;
    final match = RegExp(
      r'''["']?token["']?\s*[:=,]\s*["']([A-Za-z0-9._-]{16,})["']''',
      caseSensitive: false,
    ).firstMatch(body);
    return match?.group(1);
  }

  bool _isTrustedUri(Uri uri, bool allowPortalRedirects) {
    final ssoHost = Uri.parse(ssoBaseUrl).host;
    if (!allowPortalRedirects) {
      return uri.scheme == 'https' &&
          uri.host == ssoHost &&
          (!uri.hasPort || uri.port == 443) &&
          uri.userInfo.isEmpty;
    }
    final portalHost = Uri.parse(portalBaseUrl).host;
    final allowedHosts = {
      ssoHost,
      portalHost,
      CampusEndpoints.chaoxingPassportHost,
      CampusEndpoints.chaoxingPassportApiHost,
    };
    return uri.scheme == 'https' &&
        (!uri.hasPort || uri.port == 443) &&
        uri.userInfo.isEmpty &&
        allowedHosts.contains(uri.host);
  }

  Future<String?> _verifySso(
    Future<CampusHttpResponse> Function(
      Uri uri, {
      Uri? referer,
      bool ajax,
      bool followRedirects,
      bool allowPortalRedirects,
    }) ssoGet,
  ) async {
    final verified = await ssoGet(
      _ssoUserInfoUri,
      referer: _ssoMainPageUri,
      ajax: true,
      followRedirects: false,
    );
    Object? user;
    try {
      user = jsonDecode(verified.body);
    } on FormatException {
      // Non-JSON responses are not proof of authentication.
    }
    if (verified.statusCode != 200 ||
        verified.finalUri != _ssoUserInfoUri ||
        user is! Map ||
        user['ok'] != true ||
        user['data'] is! Map ||
        !_hasUserId(user['data']['userId'])) {
      throw const AuthException(
        '认证已提交，但门户用户信息接口未确认登录成功',
        'sso_verify_failed',
      );
    }
    return '${user['data']['userId']}';
  }

  static bool _hasUserId(Object? value) =>
      value is String ? value.isNotEmpty : value is num && value != 0;

  static Map<String, dynamic> _successfulApi(CampusHttpResponse response) {
    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const AuthException('认证接口返回结构异常', 'cims_bad_shape');
    }
    final code = '${decoded['status'] ?? ''}';
    if (code != '1000') {
      const messages = {
        '90091': '需要图形验证码，请在官方页面完成验证，未自动重试',
        '9401': '需要初始化或重置密码，请在官方页面完成',
        '9009': '认证会话已过期或需要其他认证方式，请重新登录',
        '9001': '签名无效，请重新登录',
        '9011': '账号、密码或验证码验证失败，未自动重试',
        '9052': '账号或密码错误，未自动重试',
        '9005': '服务端限制了请求频率，请稍后再试',
      };
      throw AuthException(
        messages[code] ?? '认证接口拒绝本次请求',
        messages.containsKey(code) ? code : 'auth_rejected',
      );
    }
    return decoded;
  }
}
