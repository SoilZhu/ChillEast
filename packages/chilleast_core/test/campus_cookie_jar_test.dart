import 'package:chilleast_core/chilleast_core.dart';
import 'package:test/test.dart';

void main() {
  group('CampusCookieJar', () {
    test('enforces host-only isolation vs domain cookies', () {
      final jar = CampusCookieJar();
      jar.absorbFromResponse(
        Uri.parse('https://sso.hunau.edu.cn/cas/login'),
        [
          'TGC=secret-tgc; Path=/cas; HttpOnly; Secure',
          'PORTAL_SESSION=abc; Domain=hunau.edu.cn; Path=/',
        ],
      );

      expect(
        jar.cookieHeaderFor(Uri.parse('https://sso.hunau.edu.cn/cas/login')),
        contains('TGC=secret-tgc'),
      );
      expect(
        jar.cookieHeaderFor(Uri.parse('https://xgxt.hunau.edu.cn/cas')),
        'PORTAL_SESSION=abc',
      );
      expect(
        jar.cookieHeaderFor(Uri.parse('https://sub.sso.hunau.edu.cn/cas/login')),
        'PORTAL_SESSION=abc',
      );
    });

    test('rejects cross-domain Set-Cookie headers', () {
      final jar = CampusCookieJar();
      expect(
        () => jar.absorbFromResponse(
          Uri.parse('https://sso.hunau.edu.cn/cas/login'),
          ['evil=1; Domain=evil.com; Path=/'],
        ),
        throwsA(isA<AuthException>()),
      );
    });

    test('splits folded Set-Cookie headers without breaking Expires commas', () {
      final headers = [
        'a=1; Expires=Wed, 21 Oct 2099 07:28:00 GMT; Path=/, b=2; Path=/cas',
      ];
      final split = CampusCookie.splitSetCookieHeaders(headers);
      expect(split, hasLength(2));
      expect(split[0], startsWith('a=1; Expires=Wed, 21 Oct 2099'));
      expect(split[1], 'b=2; Path=/cas');
    });

    test('sorts matching cookies longest path first and respects Secure', () {
      final jar = CampusCookieJar();
      jar.absorbFromResponse(
        Uri.parse('https://portal.hunau.edu.cn/fusion/page'),
        [
          'root=1; Path=/',
          'deep=2; Path=/fusion',
          'sec=3; Path=/; Secure',
        ],
      );

      final httpsCookies =
          jar.cookiesFor(Uri.parse('https://portal.hunau.edu.cn/fusion/home'));
      expect(httpsCookies.map((c) => c.name).toList(), ['deep', 'root', 'sec']);

      final httpCookies =
          jar.cookiesFor(Uri.parse('http://portal.hunau.edu.cn/fusion/home'));
      expect(httpCookies.map((c) => c.name).toList(), ['deep', 'root']);
    });

    test('Max-Age=0 deletes existing cookie and round-trips JSON', () {
      final now = DateTime.utc(2026, 1, 1, 12, 0, 0);
      final jar = CampusCookieJar();
      jar.absorbFromResponse(
        Uri.parse('https://xgxt.hunau.edu.cn/cas'),
        ['JSESSIONID=xyz; Path=/', 'TEMP=123; Max-Age=600; Path=/'],
        now: now,
      );
      expect(jar.length, 2);

      jar.absorbFromResponse(
        Uri.parse('https://xgxt.hunau.edu.cn/cas'),
        ['TEMP=; Max-Age=0; Path=/'],
        now: now,
      );
      expect(jar.length, 1);
      expect(jar.hasCookie('xgxt.hunau.edu.cn', 'JSESSIONID', now: now), isTrue);

      final restored = CampusCookieJar.fromJsonString(jar.toJsonString());
      expect(restored.length, 1);
      expect(
        restored.getCookie('xgxt.hunau.edu.cn', 'JSESSIONID', now: now)?.value,
        'xyz',
      );
    });
  });
}
