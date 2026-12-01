import 'dart:convert';
import 'dart:typed_data';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:pointycastle/export.dart' as pc;
import 'package:test/test.dart';

class _MockAdapter implements HttpClientAdapter {
  _MockAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);

  @override
  void close({bool force = false}) {}
}

String _encodeSpkiPublicKeyBase64(pc.RSAPublicKey key) {
  Uint8List derLength(int len) {
    if (len < 128) return Uint8List.fromList([len]);
    final bytes = <int>[];
    var v = len;
    while (v > 0) {
      bytes.insert(0, v & 0xff);
      v >>= 8;
    }
    return Uint8List.fromList([0x80 | bytes.length, ...bytes]);
  }

  Uint8List derTag(int tag, List<int> content) =>
      Uint8List.fromList([tag, ...derLength(content.length), ...content]);

  Uint8List derBigInt(BigInt value) {
    var hex = value.toRadixString(16);
    if (hex.length.isOdd) hex = '0$hex';
    final bytes = <int>[
      for (var i = 0; i < hex.length; i += 2)
        int.parse(hex.substring(i, i + 2), radix: 16),
    ];
    if (bytes.isEmpty || (bytes.first & 0x80) != 0) {
      bytes.insert(0, 0);
    }
    return derTag(0x02, bytes);
  }

  final pkcs1 = derTag(0x30, [
    ...derBigInt(key.modulus!),
    ...derBigInt(key.exponent!),
  ]);
  final algId = derTag(0x30, [
    // rsaEncryption OID 1.2.840.113549.1.1.1 + NULL
    0x06, 0x09, 0x2a, 0x86, 0x48, 0x86, 0xf7, 0x0d, 0x01, 0x01, 0x01,
    0x05, 0x00,
  ]);
  final bitString = derTag(0x03, [0x00, ...pkcs1]);
  final spki = derTag(0x30, [...algId, ...bitString]);
  return base64Encode(spki);
}

pc.AsymmetricKeyPair<pc.RSAPublicKey, pc.RSAPrivateKey> _generateRsaKeyPair() {
  final rnd = pc.FortunaRandom()
    ..seed(pc.KeyParameter(Uint8List.fromList(List.generate(32, (i) => i + 1))));
  final gen = pc.RSAKeyGenerator()
    ..init(
      pc.ParametersWithRandom(
        pc.RSAKeyGeneratorParameters(BigInt.from(65537), 1024, 12),
        rnd,
      ),
    );
  final pair = gen.generateKeyPair();
  return pc.AsymmetricKeyPair(
    pair.publicKey as pc.RSAPublicKey,
    pair.privateKey as pc.RSAPrivateKey,
  );
}

const _ssoLoginHtml = '''
<html>
<body>
<form id="fm1" action="/cas/login?service=https%3A%2F%2Fportal.hunau.edu.cn%2Flogin" method="post">
  <input type="hidden" name="execution" value="e1s1" />
  <input type="hidden" name="_eventId" value="submit" />
  <input type="hidden" name="sig_response" value="" />
</form>
<script>
CIMS.init({
  host: 'https://sso.hunau.edu.cn/cims',
  sig_request: 'REQ_SIGN_1:APP_SIGN_1',
  formid: 'fm1',
  postaction: '/cas/login?service=https%3A%2F%2Fportal.hunau.edu.cn%2Flogin',
  postArgument: 'sig_response',
  version: 'v2'
});
</script>
</body>
</html>
''';

void main() {
  group('CIMS & PortalIdentity', () {
    test('decodeCimsUri preserves base64 reserved percent encodings', () {
      expect(decodeCimsUri('abc%3D%2B%2F%20xyz'), 'abc%3D%2B%2F xyz');
    });

    test('CimsLoginBootstrap.parse extracts config and hidden fields', () {
      final state = CimsLoginBootstrap.parse(
        _ssoLoginHtml,
        Uri.parse(
          'https://sso.hunau.edu.cn/cas/login?service=https%3A%2F%2Fportal.hunau.edu.cn%2Flogin',
        ),
      );
      expect(state.sign, 'REQ_SIGN_1');
      expect(state.appSignature, 'APP_SIGN_1');
      expect(state.signatureField, 'sig_response');
      expect(
        state.fields.any((f) => f.key == 'execution' && f.value == 'e1s1'),
        isTrue,
      );
    });

    test('encryptCimsPassword encrypts password|token with RSA PKCS#1', () {
      final pair = _generateRsaKeyPair();
      final pubB64 = _encodeSpkiPublicKeyBase64(pair.publicKey);
      final encryptedB64 =
          encryptCimsPassword(pubB64, 'INTERNATIONAL', 'pass123', 'tok456');

      final decryptor = pc.PKCS1Encoding(pc.RSAEngine())
        ..init(false, pc.PrivateKeyParameter<pc.RSAPrivateKey>(pair.privateKey));
      final plain = utf8.decode(decryptor.process(base64Decode(encryptedB64)));
      expect(plain, 'pass123|tok456');
    });

    test('encryptCimsPassword rejects SM2 and unknown encryptors', () {
      expect(
        () => encryptCimsPassword('abc', 'NATIONAL', 'p', 't'),
        throwsA(isA<AuthException>()),
      );
      expect(
        () => encryptCimsPassword('abc', 'OTHER', 'p', 't'),
        throwsA(isA<AuthException>()),
      );
    });

    test('PortalIdentity.parse extracts student ID and real name', () {
      final id = PortalIdentity.parse(
        '<html><body><div class="infoTxt"><em>张三</em><span>学号：20230001</span></div></body></html>',
      );
      expect(id, const PortalIdentity(username: '20230001', realName: '张三'));

      expect(
        PortalIdentity.parse(
          '<div class="infoTxt"><em>张三</em>学号：20230001</div><input type="password">',
        ),
        isNull,
      );
    });
  });

  group('HunauAuthGateway', () {
    test('performs full CIMS/CAS + portal login and populates targetJar',
        () async {
      final pair = _generateRsaKeyPair();
      final pubB64 = _encodeSpkiPublicKeyBase64(pair.publicKey);

      final adapter = _MockAdapter((options) async {
        final uri = options.uri;
        if (uri.host == 'sso.hunau.edu.cn' && uri.path == '/cas/login') {
          if (options.method == 'GET') {
            return ResponseBody.fromString(
              _ssoLoginHtml,
              200,
              headers: {
                'content-type': ['text/html'],
              },
            );
          }
          return ResponseBody.fromString(
            '',
            302,
            headers: {
              'location': ['https://portal.hunau.edu.cn/login?ticket=ST-99'],
              'set-cookie': ['TGC=tgc-val; Path=/cas; HttpOnly'],
            },
          );
        }
        if (uri.path == '/cims/login.html') {
          return ResponseBody.fromString('<html>iframe</html>', 200);
        }
        if (uri.path == '/cims/api/verify/getqrcode') {
          return ResponseBody.fromString(
            jsonEncode({'status': 1000, 'token': 'qr1', 'policy': '0', 'authtypes': '8'}),
            200,
          );
        }
        if (uri.path == '/cims/api/verify/othertype') {
          return ResponseBody.fromString(
            jsonEncode({
              'status': 1000,
              'response_body': {
                'token': 'pw-tok',
                'publicKey': pubB64,
                'encryptor': 'INTERNATIONAL',
              },
            }),
            200,
          );
        }
        if (uri.path == '/cims/api/verify/checkAuthcode') {
          return ResponseBody.fromString(
            jsonEncode({
              'status': 1000,
              'response_body': {'usersign': 'AUTH|Zm9v|YmFy'},
            }),
            200,
          );
        }
        if (uri.host == 'portal.hunau.edu.cn' && uri.path == '/login') {
          return ResponseBody.fromString(
            '',
            302,
            headers: {
              'location': ['/fusion/workspace'],
              'set-cookie': ['PORTAL=p123; Path=/'],
            },
          );
        }
        if (uri.host == 'portal.hunau.edu.cn' &&
            uri.path == '/fusion/workspace') {
          return ResponseBody.fromString(
            '<html><div class="infoTxt"><em>李四</em><span>学工号：20230002</span></div></html>',
            200,
          );
        }
        return ResponseBody.fromString('not found', 404);
      });

      final gateway = HunauAuthGateway(
        clientFactory: (jar) => CampusHttpClient(
          cookieJar: jar,
          dio: Dio()..httpClientAdapter = adapter,
        ),
      );
      final targetJar = CampusCookieJar();
      final result = await gateway.login(
        '20230002',
        'secret',
        targetJar: targetJar,
      );

      expect(result.identity,
          const PortalIdentity(username: '20230002', realName: '李四'));
      expect(targetJar.hasCookie('sso.hunau.edu.cn', 'TGC'), isTrue);
      expect(targetJar.hasCookie('portal.hunau.edu.cn', 'PORTAL'), isTrue);
    });

    test('exchangeCasTicket acquires subsystem JSESSIONID and detects expired TGC',
        () async {
      var tgcValid = true;
      final adapter = _MockAdapter((options) async {
        final uri = options.uri;
        if (uri.host == 'sso.hunau.edu.cn' && uri.path == '/cas/login') {
          if (!tgcValid) {
            return ResponseBody.fromString('<html>login</html>', 200);
          }
          return ResponseBody.fromString(
            '',
            302,
            headers: {
              'location': ['https://xgxt.hunau.edu.cn/cas?ticket=ST-XGXT'],
            },
          );
        }
        if (uri.host == 'xgxt.hunau.edu.cn' && uri.path == '/cas') {
          return ResponseBody.fromString(
            '',
            302,
            headers: {
              'location': ['/wap/main/welcome'],
              'set-cookie': ['JSESSIONID=xgxt-jsess; Path=/'],
            },
          );
        }
        if (uri.host == 'xgxt.hunau.edu.cn' &&
            uri.path == '/wap/main/welcome') {
          return ResponseBody.fromString('<html>welcome</html>', 200);
        }
        return ResponseBody.fromString('', 404);
      });

      final jar = CampusCookieJar();
      final client = CampusHttpClient(
        cookieJar: jar,
        dio: Dio()..httpClientAdapter = adapter,
      );
      final gateway = HunauAuthGateway();

      await gateway.exchangeCasTicket(
        client,
        serviceUri: Uri.parse(CampusEndpoints.xgxtCasUrl),
        expectedHost: 'xgxt.hunau.edu.cn',
        sessionCookieName: 'JSESSIONID',
      );
      expect(jar.hasCookie('xgxt.hunau.edu.cn', 'JSESSIONID'), isTrue);

      tgcValid = false;
      await expectLater(
        gateway.exchangeCasTicket(
          client,
          serviceUri: Uri.parse(CampusEndpoints.xgxtCasUrl),
          expectedHost: 'xgxt.hunau.edu.cn',
          sessionCookieName: 'JSESSIONID',
        ),
        throwsA(isA<SessionExpiredException>()),
      );
    });

    test('fetchYdjwxtToken extracts token from hash fragment redirect',
        () async {
      final adapter = _MockAdapter((options) async {
        if (options.uri.host == 'auth.chaoxing.com') {
          return ResponseBody.fromString(
            '',
            302,
            headers: {
              'location': [
                'https://ydjwxt.hunau.edu.cn/hnnydx/#/login?token=jwt.payload.sig',
              ],
            },
          );
        }
        return ResponseBody.fromString('', 200);
      });

      final client = CampusHttpClient(
        dio: Dio()..httpClientAdapter = adapter,
      );
      final token = await HunauAuthGateway().fetchYdjwxtToken(client);
      expect(token, 'jwt.payload.sig');
    });
  });
}
