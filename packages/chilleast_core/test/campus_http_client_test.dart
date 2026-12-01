import 'dart:convert';
import 'dart:typed_data';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:test/test.dart';

class _MockAdapter implements HttpClientAdapter {
  _MockAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  group('CampusHttpClient', () {
    test('follows redirects hop-by-hop and isolates host-only cookies',
        () async {
      final adapter = _MockAdapter((options) async {
        final uri = options.uri;
        if (uri.host == 'sso.hunau.edu.cn') {
          return ResponseBody.fromString(
            '',
            302,
            headers: {
              'location': ['http://portal.hunau.edu.cn/login?ticket=ST-1'],
              'set-cookie': ['TGC=tgc123; Path=/cas; HttpOnly'],
            },
          );
        }
        if (uri.host == 'portal.hunau.edu.cn' && uri.path == '/login') {
          return ResponseBody.fromString(
            '',
            302,
            headers: {
              'location': ['/fusion/workspace'],
              'set-cookie': ['SESSION=portal-sess; Path=/'],
            },
          );
        }
        return ResponseBody.fromString(
          'ok',
          200,
          headers: {
            'content-type': ['text/plain; charset=utf-8'],
          },
        );
      });

      final dio = Dio(BaseOptions(followRedirects: false, validateStatus: (_) => true))
        ..httpClientAdapter = adapter;
      final client = CampusHttpClient(dio: dio);

      final res = await client.get(
        Uri.parse('https://sso.hunau.edu.cn/cas/login'),
      );

      expect(res.statusCode, 200);
      expect(
        res.finalUri.toString(),
        'https://portal.hunau.edu.cn/fusion/workspace',
      );
      expect(res.hops, hasLength(3));

      // Verify http://portal.hunau.edu.cn was upgraded to https://
      expect(adapter.requests[1].uri.scheme, 'https');
      expect(adapter.requests[1].uri.queryParameters['ticket'], 'ST-1');

      // TGC must NOT be sent to portal.hunau.edu.cn
      expect(adapter.requests[1].headers['Cookie'], isNull);
      // SESSION from /login must be sent to /fusion/workspace
      expect(adapter.requests[2].headers['Cookie'], 'SESSION=portal-sess');
    });

    test('blocks untrusted redirects via guard', () async {
      final adapter = _MockAdapter((options) async {
        return ResponseBody.fromString(
          '',
          302,
          headers: {
            'location': ['https://evil.example.com/phish'],
          },
        );
      });
      final dio = Dio()..httpClientAdapter = adapter;
      final client = CampusHttpClient(dio: dio);

      await expectLater(
        client.get(
          Uri.parse('https://sso.hunau.edu.cn/cas/login'),
          guard: (u) => u.host == 'sso.hunau.edu.cn',
        ),
        throwsA(isA<AuthException>()),
      );
    });

    test('blocks 307/308 POST resubmit and downgrades 302 POST to GET',
        () async {
      final adapter307 = _MockAdapter((_) async {
        return ResponseBody.fromString(
          '',
          307,
          headers: {
            'location': ['https://sso.hunau.edu.cn/next'],
          },
        );
      });
      final client307 = CampusHttpClient(
        dio: Dio()..httpClientAdapter = adapter307,
      );
      await expectLater(
        client307.postForm(
          Uri.parse('https://sso.hunau.edu.cn/submit'),
          {'a': '1'},
        ),
        throwsA(isA<AuthException>()),
      );

      final adapter302 = _MockAdapter((options) async {
        if (options.method == 'POST') {
          return ResponseBody.fromString(
            '',
            302,
            headers: {
              'location': ['https://sso.hunau.edu.cn/done'],
            },
          );
        }
        return ResponseBody.fromString(
          jsonEncode({'ok': true}),
          200,
          headers: {
            'content-type': ['application/json'],
          },
        );
      });
      final client302 = CampusHttpClient(
        dio: Dio()..httpClientAdapter = adapter302,
      );
      final res = await client302.postForm(
        Uri.parse('https://sso.hunau.edu.cn/submit'),
        {'a': '1'},
      );
      expect(res.statusCode, 200);
      expect(adapter302.requests[1].method, 'GET');
    });
  });
}
