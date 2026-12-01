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

ResponseBody _text(
  String body, {
  int statusCode = 200,
  Map<String, List<String>> headers = const {},
}) =>
    ResponseBody.fromString(
      body,
      statusCode,
      headers: {
        'content-type': ['text/html; charset=utf-8'],
        ...headers,
      },
    );

ResponseBody _json(Map<String, dynamic> body, {int statusCode = 200}) =>
    ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        'content-type': ['application/json; charset=utf-8'],
      },
    );

void main() {
  group('CampusCardGatewayImpl & TransactionGatewayImpl', () {
    test('authenticates, fetches payment code with 55s cache, and persists card info',
        () async {
      var virtualCardCalls = 0;
      final dio = Dio();
      dio.httpClientAdapter = _StubAdapter((options) async {
        final uri = options.uri;
        if (uri.host == 'auth.chaoxing.com') {
          return _text('', statusCode: 302, headers: {
            'location': [
              'https://fin-serv.hunau.edu.cn/homeCX/openHomePage?openid=abc123openid'
            ]
          });
        }
        if (uri.path.contains('openHomePage')) {
          return _text('<html>home</html>');
        }
        if (uri.path.contains('openVirtualcard')) {
          virtualCardCalls++;
          return _text('''
            <html>
              <img id="qrcode" src="data:image/png;base64,ZmFrZXFy" />
              <input id="code" value="99887766" />
              <p class="bdb">张三:20230001 余额:42.50</p>
            </html>
          ''');
        }
        return _text('not found', statusCode: 404);
      });

      final store = InMemoryKeyValueStore();
      final cardGateway = CampusCardGatewayImpl(
        dio: dio,
        keyValueStore: store,
      );

      final code1 = await cardGateway.fetchPaymentCode();
      expect(code1.qrBase64, 'ZmFrZXFy');
      expect(code1.paycode, '99887766');
      expect(code1.openid, 'abc123openid');
      expect(virtualCardCalls, 1);

      // Served from 55s cache
      final code2 = await cardGateway.fetchPaymentCode();
      expect(code2.paycode, '99887766');
      expect(virtualCardCalls, 1);

      // Force refresh bypasses cache
      final code3 = await cardGateway.fetchPaymentCode(forceRefresh: true);
      expect(code3.paycode, '99887766');
      expect(virtualCardCalls, 2);

      // Persisted card info
      final stored = await cardGateway.getStoredCardInfo();
      expect(stored, isNotNull);
      expect(stored!.name, '张三');
      expect(stored.idserial, '20230001');
      expect(stored.balance, '42.50');
    });

    test('createWeChatOrder and getAlipayForm send encrypted datajson payloads',
        () async {
      final dio = Dio();
      dio.httpClientAdapter = _StubAdapter((options) async {
        final path = options.uri.path;
        if (options.uri.host == 'auth.chaoxing.com') {
          return _text('', statusCode: 302, headers: {
            'location': [
              'https://fin-serv.hunau.edu.cn/homeCX/openHomePage?openid=openid999'
            ]
          });
        }
        if (path.contains('openHomePage') || path.contains('openCardPay')) {
          return _text('<html>ok</html>');
        }
        if (path.contains('openVirtualcard')) {
          return _text('''
            <img id="qrcode" src="data:image/png;base64,QQ==" />
            <input id="code" value="112233" />
            <p class="bdb">李四:20230002 余额:10.00</p>
          ''');
        }
        if (path.contains('userlastbind')) {
          return _json({
            'datajson': DkywCrypto.encryptPayload({'success': true})
          });
        }
        if (path.contains('transferFromAlipay2Card')) {
          return _json({
            'datajson': DkywCrypto.encryptPayload({
              'success': true,
              'resultData': {
                'htmlpost': '<form action="https://alipay.example"></form>',
              },
            })
          });
        }
        if (path.contains('transferFromWx2Card')) {
          return _json({
            'datajson': DkywCrypto.encryptPayload({
              'success': true,
              'resultData': {
                'partnerjourno': 'pj123',
                'mweb_url': 'https://wx.tenpay.com/pay?a=1',
                'returnurl': 'https://fin-serv.hunau.edu.cn/ret',
              },
            })
          });
        }
        return _text('not found', statusCode: 404);
      });

      final cardGateway = CampusCardGatewayImpl(
        dio: dio,
        keyValueStore: InMemoryKeyValueStore(),
      );

      final form = await cardGateway.getAlipayForm(50.0);
      expect(form, contains('<form'));

      final wxOrder = await cardGateway.createWeChatOrder(20.0);
      expect(wxOrder.partnerjourno, 'pj123');
      expect(wxOrder.mwebUrl, 'https://wx.tenpay.com/pay?a=1');
    });

    test('TransactionGatewayImpl queries encrypted transactions and retries on expiry',
        () async {
      var tradeCalls = 0;
      var authForceCount = 0;
      final dio = Dio();
      dio.httpClientAdapter = _StubAdapter((options) async {
        final path = options.uri.path;
        if (path.contains('openQueryCardSelfTrade')) {
          return _text('<html>trade page</html>');
        }
        if (path.contains('queryCardSelfTradeList')) {
          tradeCalls++;
          final body = options.data as Map<String, dynamic>;
          expect(body['datajson'], isA<String>());
          if (tradeCalls == 1) {
            return _json({
              'datajson': DkywCrypto.encryptPayload({
                'success': false,
                'message': 'openid无效',
              }),
            });
          }
          return _json({
            'datajson': DkywCrypto.encryptPayload({
              'success': true,
              'resultData': [
                {
                  'mername': '芷兰食堂',
                  'txamt': '-12.50',
                  'txdate': '2026-12-01 12:00:00',
                  'tradeType': '1',
                },
              ],
            }),
          });
        }
        return _text('not found', statusCode: 404);
      });

      final delegate = _FakeDelegate(onAuth: (force) async {
        if (force) authForceCount++;
        return 'openid_${authForceCount + 1}';
      });
      final txGateway = TransactionGatewayImpl(
        dio: dio,
        sessionDelegate: delegate,
      );

      final records = await txGateway.queryTransactions(
        beginDate: '2026-11-25',
        endDate: '2026-12-01',
        tradeType: TransactionType.all.value,
      );

      expect(tradeCalls, 2);
      expect(authForceCount, 1);
      expect(records, hasLength(1));
      expect(records.first.merchantName, '芷兰食堂');
      expect(records.first.amount, '-12.50');
      expect(records.first.toJson()['merchantName'], '芷兰食堂');
    });
  });
}

class _FakeDelegate extends ElectricitySessionDelegate {
  _FakeDelegate({required this.onAuth});
  final Future<String?> Function(bool force) onAuth;
  String? _openid;

  @override
  String? get openid => _openid;

  @override
  Future<String?> ensureAuthenticated({bool force = false}) async {
    _openid = await onAuth(force);
    return _openid;
  }
}
