import 'dart:convert';
import 'dart:typed_data';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:test/test.dart';

class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.handler);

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

void main() {
  group('CloudiskParser', () {
    test('parses session constants and ignores p_auth_token', () {
      const html = '''
        <script>
          var p_auth_token = "wrong_token";
          var cx_p_token = "also_wrong";
          const encstr = "enc_abc";
          const rootdir = "root_123";
          const currentPuid = "998877";
          const _token = "real_32_hex_token";
        </script>
      ''';
      final session = CloudiskParser.parseSession(html);
      expect(session.enc, 'enc_abc');
      expect(session.rootDirId, 'root_123');
      expect(session.puid, '998877');
      expect(session.token, 'real_32_hex_token');
    });

    test('throws SessionExpiredException when constants are missing', () {
      expect(
        () => CloudiskParser.parseSession('<html>login</html>'),
        throwsA(isA<SessionExpiredException>()),
      );
    });
  });

  group('CloudiskGatewayImpl', () {
    test('follows SSO 302 chain, lists, uploads, downloads, and deletes',
        () async {
      final dio = Dio();
      dio.httpClientAdapter = _StubAdapter((options) async {
        final uri = options.uri;
        if (uri.host == 'pan-yz.cldisk.com' && uri.path == '/') {
          return ResponseBody.fromString('', 302, headers: {
            'location': ['https://pan-yz.chaoxing.com/redirectWithCookies']
          });
        }
        if (uri.host == 'pan-yz.chaoxing.com') {
          return ResponseBody.fromString('', 302, headers: {
            'location': ['https://pan-yz.cldisk.com/writecookies']
          });
        }
        if (uri.path == '/writecookies') {
          return ResponseBody.fromString('''
            <script>
              const encstr = "enc1";
              const rootdir = "fld0";
              const currentPuid = "p123";
              const _token = "tok1";
            </script>
          ''', 200);
        }
        if (uri.path == '/opt/listres') {
          return ResponseBody.fromString(
            jsonEncode({
              'totalCount': 1,
              'list': [
                {'resid': 'r1', 'name': 'backup.json'},
              ],
            }),
            200,
          );
        }
        if (uri.path == '/pcuserpanUpload/generateUploadUrl') {
          return ResponseBody.fromString(
            jsonEncode({'uploadUrl': '/upload/target'}),
            200,
          );
        }
        if (uri.path == '/upload/target') {
          return ResponseBody.fromString(
            jsonEncode({
              'result': true,
              'data': {'resid': 'r2', 'size': 4},
            }),
            200,
          );
        }
        if (uri.path == '/download/downloadFileV2') {
          return ResponseBody.fromString('', 302, headers: {
            'location': ['https://d0.cldisk.com/file/r2']
          });
        }
        if (uri.host == 'd0.cldisk.com') {
          return ResponseBody.fromBytes(Uint8List.fromList([10, 20, 30, 40]), 200);
        }
        if (uri.path == '/opt/delres') {
          return ResponseBody.fromString(jsonEncode({'success': true}), 200);
        }
        return ResponseBody.fromString('not found', 404);
      });

      final gateway = CloudiskGatewayImpl(dio: dio);

      final session = await gateway.ensureSession();
      expect(session.puid, 'p123');

      final list = await gateway.listRes(parentId: session.rootDirId);
      expect(list.totalCount, 1);
      expect(list.entries.first['resid'], 'r1');

      final uploaded = await gateway.uploadJson(
        folderId: session.rootDirId,
        filename: 'test.json',
        bytes: [1, 2, 3, 4],
      );
      expect(uploaded['resid'], 'r2');

      final downloaded = await gateway.downloadBytes(
        resid: 'r2',
        encryptedId: 'e2',
        puid: session.puid,
        folderId: session.rootDirId,
      );
      expect(downloaded, [10, 20, 30, 40]);

      await gateway.deleteRes(
        resid: 'r2',
        encryptedId: 'e2',
        puid: session.puid,
      );
    });

    test('throws SessionExpiredException if SSO bounces to passport', () async {
      final dio = Dio();
      dio.httpClientAdapter = _StubAdapter((options) async {
        return ResponseBody.fromString('', 302, headers: {
          'location': ['https://passport2.chaoxing.com/login']
        });
      });

      final gateway = CloudiskGatewayImpl(dio: dio);
      await expectLater(
        () => gateway.ensureSession(),
        throwsA(isA<SessionExpiredException>()),
      );
    });
  });
}
