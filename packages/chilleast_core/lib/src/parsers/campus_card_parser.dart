import '../contracts/campus_exception.dart';
import '../models/campus_card_models.dart';

/// 校园卡付款码 HTML 解析结果
class CampusCardPaymentCodeHtmlResult {
  final String? qrBase64;
  final String? paycode;
  final String? infoText;

  const CampusCardPaymentCodeHtmlResult({
    this.qrBase64,
    this.paycode,
    this.infoText,
  });
}

/// 校园卡与金融服务平台纯 Dart 解析器
class CampusCardParser {
  CampusCardParser._();

  /// 从重定向终态 URL 或 HTML 正文中提取 OpenID
  static String? extractOpenId(String body, Uri finalUri) {
    String? openid = finalUri.queryParameters['openid'];
    openid ??= RegExp(r'openHomePage\?openid=([A-Za-z0-9]+)')
        .firstMatch(body)
        ?.group(1);
    openid ??= RegExp(r'''openid["'=:\s]+([A-Fa-f0-9]{32,})''')
        .firstMatch('$body $finalUri')
        ?.group(1);
    if (openid == null || openid.isEmpty) return null;
    return openid;
  }

  /// 判断页面是否落入错误页、资源受限页或 CAS 登录页
  static bool isErrorOrExpiredHtml(
    String html, {
    Uri? realUri,
    String? requiredMarker,
  }) {
    final landedOnErrorPage =
        realUri != null && realUri.path.contains('errorPage');
    final isResourceLimited =
        html.contains('资源受限') || html.contains('页面丢失');
    final isCasLogin =
        (html.contains('cas/login') || html.contains('统一身份认证')) &&
            (requiredMarker == null || !html.contains(requiredMarker));
    return landedOnErrorPage || isResourceLimited || isCasLogin;
  }

  /// 解析付款码页面 HTML 中的二维码 Base64、paycode 与个人信息文本
  static CampusCardPaymentCodeHtmlResult parsePaymentCodeHtml(String html) {
    final qrMatch = RegExp(
      r'id="qrcode".*?src="data:image/png;base64,(.*?)"',
      dotAll: true,
    ).firstMatch(html);
    final qrBase64 =
        qrMatch?.group(1)?.replaceAll('\n', '').replaceAll('\r', '').trim();

    final codeMatch = RegExp(r'id="code"\s+value="(.*?)"').firstMatch(html);
    final paycode = codeMatch?.group(1);

    final infoMatch = RegExp(r'<p class="bdb">(.*?)<\/p>').firstMatch(html);
    final infoText = infoMatch?.group(1);

    return CampusCardPaymentCodeHtmlResult(
      qrBase64: (qrBase64 != null && qrBase64.isNotEmpty) ? qrBase64 : null,
      paycode: (paycode != null && paycode.isNotEmpty) ? paycode : null,
      infoText: infoText,
    );
  }

  /// 解析 `<p class="bdb">` 文本中的姓名、学号与余额
  static CampusCardInfo? parseInfoText(String infoText, {String? openid}) {
    final regExp = RegExp(r'([^：:\s]+)[：:]([0-9]+).*?余额[：:]([0-9.]+)');
    final match = regExp.firstMatch(infoText);
    if (match == null) return null;
    return CampusCardInfo(
      name: match.group(1)!.trim(),
      idserial: match.group(2)!.trim(),
      balance: match.group(3)!.trim(),
      openid: openid,
    );
  }

  /// 多维度扫描 HTML 中的姓名、学号与余额（兜底方案）
  static CampusCardInfo? deepScanInfo(
    String html, {
    String? openid,
    String? fallbackBalance,
  }) {
    final nameMatch =
        RegExp(r'id="username"\s+value="([^"]+)"').firstMatch(html) ??
            RegExp(r'name="username"\s+value="([^"]+)"').firstMatch(html);
    final idMatch =
        RegExp(r'id="idserial"\s+value="([^"]+)"').firstMatch(html) ??
            RegExp(r'name="idserial"\s+value="([^"]+)"').firstMatch(html);
    final balanceDeepMatch =
        RegExp(r'余额(?:<\/?[^>]+>|[：:\s])*([0-9]+\.[0-9]+)').firstMatch(html) ??
            RegExp(r'([0-9]+\.[0-9]+)元').firstMatch(html);

    if (nameMatch == null || idMatch == null) return null;
    return CampusCardInfo(
      name: nameMatch.group(1)!.trim(),
      idserial: idMatch.group(1)!.trim(),
      balance: balanceDeepMatch?.group(1) ?? fallbackBalance ?? '0.00',
      openid: openid,
    );
  }

  /// 格式化充值金额：整数去小数点，小数保留两位
  static String formatAmount(double amount) {
    return amount == amount.roundToDouble()
        ? amount.toInt().toString()
        : amount.toStringAsFixed(2);
  }

  /// 解析支付宝充值下单响应，返回跳转表单 HTML
  static String parseAlipayFormResponse(dynamic data) {
    if (data is Map) {
      if (data['success'] == true || data['success'] == 'true') {
        final resultData = data['resultData'];
        if (resultData is Map && resultData['htmlpost'] != null) {
          return resultData['htmlpost'].toString();
        }
      }
      final msg = data['message'] ?? data['msg'] ?? '获取支付宝支付表单失败';
      throw CampusException(msg.toString());
    }
    throw const CampusException('获取支付宝支付表单失败：响应格式异常');
  }

  /// 解析微信充值下单响应，返回 [WeChatRechargeOrder]
  static WeChatRechargeOrder parseWeChatOrderResponse(dynamic data) {
    if (data is Map) {
      if (data['success'] == true || data['success'] == 'true') {
        final resultData = data['resultData'];
        if (resultData is Map && resultData['mweb_url'] != null) {
          var returnurl = resultData['returnurl']?.toString() ?? '';
          if (returnurl.contains('%')) {
            try {
              returnurl = Uri.decodeComponent(returnurl);
            } catch (_) {}
          }
          if (returnurl.startsWith('http://')) {
            returnurl = returnurl.replaceFirst('http://', 'https://');
          }
          return WeChatRechargeOrder(
            partnerjourno: resultData['partnerjourno']?.toString() ?? '',
            mwebUrl: resultData['mweb_url'].toString(),
            returnurl: returnurl,
            redirectUrl: resultData['redirect_url']?.toString(),
            prepayId: resultData['prepay_id']?.toString(),
          );
        }
      }
      final msg = data['message'] ?? data['msg'] ?? '创建微信充值订单失败';
      throw CampusException(msg.toString());
    }
    throw const CampusException('创建微信充值订单失败：响应格式异常');
  }

  /// 从微信 H5 支付页 HTML 中提取 `weixin://wap/pay?...` 唤醒链接
  static String? extractWeChatDeepLink(String html) {
    final match =
        RegExp(r'''(weixin://wap/pay\?[^"'\s<>\)]+)''').firstMatch(html);
    if (match == null) return null;
    return match.group(1)!.replaceAll('&amp;', '&');
  }

  /// 解析微信支付状态查询响应
  static WeChatPayStatusResult parseWeChatPayStatus({
    required String location,
    required String realPath,
    required String body,
  }) {
    if (location.contains('paySuccess') || realPath.contains('paySuccess')) {
      return WeChatPayStatusResult(isSuccess: true, isPending: false);
    }

    if (body.contains('微信支付订单查询中') || body.contains('icon-wait.png')) {
      return WeChatPayStatusResult(isSuccess: false, isPending: true);
    }

    final isBodySuccess = (body.contains('支付成功') || body.contains('充值成功')) &&
        !body.contains('失败原因') &&
        !body.contains('static.css');
    if (isBodySuccess) {
      return WeChatPayStatusResult(isSuccess: true, isPending: false);
    }

    final reasonMatch =
        RegExp(r'id="message"[^>]*>([^<]+)<\/p>').firstMatch(body);
    final reason = reasonMatch?.group(1)?.trim();
    if (reason != null && reason.isNotEmpty && reason != '微信支付订单查询中') {
      return WeChatPayStatusResult(
        isSuccess: false,
        isPending: false,
        message: reason,
      );
    }

    return WeChatPayStatusResult(isSuccess: false, isPending: true);
  }
}
