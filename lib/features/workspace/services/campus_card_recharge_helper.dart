import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/utils/app_logger.dart';

/// 校园卡充值、支付下单与订单状态查询辅助类
class CampusCardRechargeHelper {
  final _logger = AppLogger.instance;
  final Dio Function() _dioProvider;
  final String? Function() _getOpenId;
  final CampusCardInfo? Function() _getCachedInfo;
  final Future<String?> Function({bool force}) _ensureAuthenticated;
  final Future<void> Function() _invalidateAndReauth;

  CampusCardRechargeHelper({
    required Dio Function() dioProvider,
    required String? Function() getOpenId,
    required CampusCardInfo? Function() getCachedInfo,
    required Future<String?> Function({bool force}) ensureAuthenticated,
    required Future<void> Function() invalidateAndReauth,
  })  : _dioProvider = dioProvider,
        _getOpenId = getOpenId,
        _getCachedInfo = getCachedInfo,
        _ensureAuthenticated = ensureAuthenticated,
        _invalidateAndReauth = invalidateAndReauth;

  /// 发送带 DKYW 动态 AES 加解密的充值 POST 请求 (对齐电费充值与 HAR)
  Future<dynamic> postCardPay(String url, Map<String, dynamic> payload,
      {bool isRetry = false}) async {
    if (_getOpenId() == null || _getCachedInfo() == null) {
      await _ensureAuthenticated(force: isRetry);
    }
    final openid = _getOpenId();
    if (openid == null) throw Exception('未授权 (OpenID 为空)');

    final dio = _dioProvider();
    final encryptedDatajson = DkywCrypto.encryptPayload(payload);

    final response = await dio.post(
      url,
      queryParameters: {
        'openid': openid,
        'connect_redirect': '1',
      },
      data: {'datajson': encryptedDatajson},
      options: Options(
        headers: {
          'User-Agent': AppConstants.campusCardUA,
          'Referer':
              'https://fin-serv.hunau.edu.cn/cardpay/openCardPay?openid=$openid&displayflag=1&id=28',
          'X-Requested-With': 'XMLHttpRequest',
          'Content-Type': 'application/json',
          'Accept': 'application/json, text/javascript, */*; q=0.01',
        },
      ),
    );

    final resData = DkywCrypto.decryptServerResponse(response.data);
    _logger.d('📥 _postCardPay ($url) decrypted: $resData');

    if (resData is Map) {
      final msg = (resData['message'] ?? resData['msg'] ?? '').toString();
      if (!isRetry &&
          (msg.contains('openid无效') ||
              msg.contains('页面丢失') ||
              msg.contains('未登录') ||
              msg.contains('会话过期') ||
              msg.contains('资源受限'))) {
        _logger.w('⚠️ Token/OpenID expired in _postCardPay, re-authenticating...');
        await _invalidateAndReauth();
        return postCardPay(url, payload, isRetry: true);
      }
    }

    return resData;
  }

  /// 提交充值请求，获取支付宝跳转表单
  Future<String> getAlipayForm(double amount) async {
    await _ensureAuthenticated();
    final info = _getCachedInfo();
    if (info == null) throw Exception('未获取到校园卡信息');

    final amountStr = CampusCardParser.formatAmount(amount);

    try {
      await postCardPay(
        'https://fin-serv.hunau.edu.cn/myaccount/userlastbind',
        {
          'payinfo': {'cardpayWay': '4'},
          'idserial': info.idserial,
        },
      );
    } catch (e) {
      _logger.w('⚠️ userlastbind failed (non-fatal): $e');
    }

    final data = await postCardPay(
      'https://fin-serv.hunau.edu.cn/alipay/transferFromAlipay2Card',
      {
        'txamt': amountStr,
        'payWay': '4',
        'openid': _getOpenId(),
        'idserial': info.idserial,
      },
    );

    try {
      return CampusCardParser.parseAlipayFormResponse(data);
    } on CampusException catch (e) {
      throw Exception(e.message);
    }
  }

  /// 提交微信充值请求，获取微信充值订单信息
  Future<WeChatRechargeOrder> createWeChatOrder(double amount) async {
    await _ensureAuthenticated();
    final info = _getCachedInfo();
    if (info == null) throw Exception('未获取到校园卡信息');

    final amountStr = CampusCardParser.formatAmount(amount);

    try {
      await postCardPay(
        'https://fin-serv.hunau.edu.cn/myaccount/userlastbind',
        {
          'payinfo': {'cardpayWay': '1'},
          'idserial': info.idserial,
        },
      );
    } catch (e) {
      _logger.w('⚠️ userlastbind failed (non-fatal): $e');
    }

    final data = await postCardPay(
      'https://fin-serv.hunau.edu.cn/wxpay/transferFromWx2Card',
      {
        'txamt': amountStr,
        'payWay': '1',
        'openid': _getOpenId(),
        'idserial': info.idserial,
        'tradetype': 'WAP',
      },
    );

    try {
      return CampusCardParser.parseWeChatOrderResponse(data);
    } on CampusException catch (e) {
      throw Exception(e.message);
    }
  }

  /// 从微信 H5 支付页 (mweb_url) 中提取 weixin://wap/pay?... 唤醒链接
  Future<String?> getWeChatDeepLink(String mwebUrl) async {
    final dio = _dioProvider();
    try {
      final response = await dio.get(
        mwebUrl,
        options: Options(
          headers: {
            'Referer': 'https://fin-serv.hunau.edu.cn/',
            'User-Agent': AppConstants.campusCardUA,
            'Accept':
                'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,image/apng,*/*;q=0.8',
            'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.8',
          },
          responseType: ResponseType.plain,
        ),
      );
      if (response.statusCode == 200 && response.data != null) {
        final html = response.data.toString();
        final deepLink = CampusCardParser.extractWeChatDeepLink(html);
        if (deepLink != null) {
          _logger.i('✅ Extracted WeChat DeepLink: $deepLink');
          return deepLink;
        }
        _logger.w(
            '⚠️ DeepLink regex not matched in wx.tenpay response: ${html.substring(0, html.length > 300 ? 300 : html.length)}');
      } else {
        _logger.w('⚠️ wx.tenpay returned status: ${response.statusCode}');
      }
    } catch (e) {
      _logger.w('⚠️ getWeChatDeepLink error: $e');
    }
    return null;
  }

  /// 查询微信充值订单状态 (HAR 中 queryWxWapPayStatus)
  Future<WeChatPayStatusResult> queryWeChatPayStatus({
    required String partnerjourno,
    required String returnurl,
  }) async {
    final openid = _getOpenId();
    if (openid == null) throw Exception('未授权 (OpenID 为空)');

    final dio = _dioProvider();
    const url = 'https://fin-serv.hunau.edu.cn/wxpay/queryWxWapPayStatus';

    try {
      final response = await dio.get(
        url,
        queryParameters: {
          'partnerjourno': partnerjourno,
          'openid': openid,
          'returnurl': returnurl,
        },
        options: Options(
          headers: {
            'User-Agent': AppConstants.campusCardUA,
            'Referer':
                'https://fin-serv.hunau.edu.cn/cardpay/openCardPay?openid=$openid',
          },
          responseType: ResponseType.plain,
          validateStatus: (status) => status != null && status < 400,
        ),
      );

      final statusCode = response.statusCode ?? 200;
      final location = response.headers.value('location') ?? '';
      final realPath = response.realUri.path;
      final body = response.data.toString();

      _logger.d(
          '🔍 queryWxWapPayStatus: status=$statusCode, location=$location, path=$realPath');

      final result = CampusCardParser.parseWeChatPayStatus(
        location: location,
        realPath: realPath,
        body: body,
      );
      if (result.isSuccess) {
        _logger.i(
            '🎉 WeChat Pay completed successfully! loc=$location, path=$realPath');
      } else if (!result.isPending && result.message != null) {
        _logger.w('⚠️ WeChat Pay failed: ${result.message}');
      }
      return result;
    } catch (e) {
      _logger.e('❌ queryWeChatPayStatus error: $e');
      return WeChatPayStatusResult(
          isSuccess: false, isPending: true, message: e.toString());
    }
  }

  /// 查询订单状态
  Future<Map<String, dynamic>> queryOrderStatus(String paycode) async {
    final openid = _getOpenId();
    if (openid == null) throw Exception('未授权 (OpenID 为空)');

    final dio = _dioProvider();
    const url = 'https://fin-serv.hunau.edu.cn/virtualcard/queryOrderStatus';
    final payload = {'paycode': paycode, 'openid': openid};

    try {
      final response = await dio.get(
        url,
        queryParameters: {
          'openid': openid,
          'connect_redirect': '1',
          'datajson': DkywCrypto.encryptPayload(payload),
        },
        options: Options(
          headers: {
            'User-Agent': AppConstants.campusCardUA,
            'X-Requested-With': 'XMLHttpRequest',
            'Accept': 'application/json, text/javascript, */*; q=0.01',
            'Referer':
                'https://fin-serv.hunau.edu.cn/virtualcard/openVirtualcard?openid=$openid&displayflag=1&id=27',
          },
          responseType: ResponseType.plain,
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      if (response.statusCode == 200 && response.data != null) {
        final decrypted =
            DkywCrypto.decryptServerResponse(response.data.toString());
        if (decrypted is Map<String, dynamic>) return decrypted;
        if (decrypted is Map) return Map<String, dynamic>.from(decrypted);
        if (response.data is Map) {
          return Map<String, dynamic>.from(response.data as Map);
        }
        throw Exception('查询状态失败：响应格式异常');
      }

      throw Exception('查询状态失败: ${response.statusCode}');
    } catch (e) {
      _logger.e('❌ queryOrderStatus error: $e');
      rethrow;
    }
  }
}
