import 'package:chilleast_core/chilleast_core.dart';
import 'package:test/test.dart';

void main() {
  group('CampusCardParser', () {
    test('extractOpenId extracts from query param, link, or hex token', () {
      expect(
        CampusCardParser.extractOpenId(
          '',
          Uri.parse('https://fin-serv.hunau.edu.cn/homeCX/openHomePage?openid=abc123'),
        ),
        'abc123',
      );
      expect(
        CampusCardParser.extractOpenId(
          '<a href="/homeCX/openHomePage?openid=xyz789">go</a>',
          Uri.parse('https://fin-serv.hunau.edu.cn/'),
        ),
        'xyz789',
      );
      expect(
        CampusCardParser.extractOpenId(
          'var openid = "0123456789abcdef0123456789abcdef";',
          Uri.parse('https://fin-serv.hunau.edu.cn/'),
        ),
        '0123456789abcdef0123456789abcdef',
      );
      expect(
        CampusCardParser.extractOpenId(
          'no token here',
          Uri.parse('https://fin-serv.hunau.edu.cn/'),
        ),
        isNull,
      );
    });

    test('isErrorOrExpiredHtml detects errorPage, resource limit, and CAS login', () {
      expect(
        CampusCardParser.isErrorOrExpiredHtml(
          '<html></html>',
          realUri: Uri.parse('https://fin-serv.hunau.edu.cn/errorPage'),
        ),
        isTrue,
      );
      expect(
        CampusCardParser.isErrorOrExpiredHtml('系统资源受限，请稍后再试'),
        isTrue,
      );
      expect(
        CampusCardParser.isErrorOrExpiredHtml(
          'https://auth.hunau.edu.cn/cas/login',
          requiredMarker: 'id="qrcode"',
        ),
        isTrue,
      );
      expect(
        CampusCardParser.isErrorOrExpiredHtml(
          '<img id="qrcode" src="..."/> cas/login',
          requiredMarker: 'id="qrcode"',
        ),
        isFalse,
      );
    });

    test('parsePaymentCodeHtml extracts qrBase64, paycode, and infoText', () {
      const html = '''
      <p class="bdb">张三：202440800001 余额：45.50元</p>
      <img id="qrcode" class="code" src="data:image/png;base64,iVBORw0KGgo=\n" />
      <input type="hidden" id="code" value="99887766" />
      ''';
      final result = CampusCardParser.parsePaymentCodeHtml(html);
      expect(result.qrBase64, 'iVBORw0KGgo=');
      expect(result.paycode, '99887766');
      expect(result.infoText, '张三：202440800001 余额：45.50元');
    });

    test('parseInfoText and deepScanInfo parse CampusCardInfo', () {
      final info = CampusCardParser.parseInfoText(
        '李四:202440800002 余额:12.34元',
        openid: 'op1',
      );
      expect(info, isNotNull);
      expect(info!.name, '李四');
      expect(info.idserial, '202440800002');
      expect(info.balance, '12.34');
      expect(info.openid, 'op1');

      const deepHtml = '''
      <input id="username" value="王五" />
      <input name="idserial" value="202440800003" />
      <span>余额</span><span>88.90</span>
      ''';
      final deep = CampusCardParser.deepScanInfo(deepHtml, openid: 'op2');
      expect(deep, isNotNull);
      expect(deep!.name, '王五');
      expect(deep.idserial, '202440800003');
      expect(deep.balance, '88.90');
    });

    test('formatAmount formats integers and decimals cleanly', () {
      expect(CampusCardParser.formatAmount(50.0), '50');
      expect(CampusCardParser.formatAmount(12.5), '12.50');
    });

    test('parseAlipayFormResponse and parseWeChatOrderResponse handle valid and error payloads', () {
      expect(
        CampusCardParser.parseAlipayFormResponse({
          'success': true,
          'resultData': {'htmlpost': '<form></form>'},
        }),
        '<form></form>',
      );
      expect(
        () => CampusCardParser.parseAlipayFormResponse({'success': false, 'msg': '余额不足'}),
        throwsA(isA<CampusException>()),
      );

      final order = CampusCardParser.parseWeChatOrderResponse({
        'success': 'true',
        'resultData': {
          'partnerjourno': 'PJ001',
          'mweb_url': 'https://wx.tenpay.com/cgi-bin/mmpayweb-bin/checkmweb?prepay_id=1',
          'returnurl': 'http%3A%2F%2Ffin-serv.hunau.edu.cn%2Fret',
        },
      });
      expect(order.partnerjourno, 'PJ001');
      expect(order.returnurl, 'https://fin-serv.hunau.edu.cn/ret');
    });

    test('extractWeChatDeepLink and parseWeChatPayStatus work as expected', () {
      const wxHtml = 'var url="weixin://wap/pay?prepayid%3D123&amp;package=WAP";';
      expect(
        CampusCardParser.extractWeChatDeepLink(wxHtml),
        'weixin://wap/pay?prepayid%3D123&package=WAP',
      );

      expect(
        CampusCardParser.parseWeChatPayStatus(
          location: '/wxpay/paySuccess',
          realPath: '/',
          body: '',
        ).isSuccess,
        isTrue,
      );
      expect(
        CampusCardParser.parseWeChatPayStatus(
          location: '',
          realPath: '/',
          body: '微信支付订单查询中',
        ).isPending,
        isTrue,
      );
      final failRes = CampusCardParser.parseWeChatPayStatus(
        location: '',
        realPath: '/',
        body: '<p id="message">订单已关闭</p>',
      );
      expect(failRes.isSuccess, isFalse);
      expect(failRes.isPending, isFalse);
      expect(failRes.message, '订单已关闭');
    });
  });
}
