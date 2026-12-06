import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';

/// 校园卡充值、支付下单与订单状态查询辅助类（委托给 `chilleast_core`）。
class CampusCardRechargeHelper {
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

  CampusCardGatewayImpl _buildGateway() => CampusCardGatewayImpl(
        dio: _dioProvider(),
        keyValueStore: InMemoryKeyValueStore(),
        clearDomainCookies: _invalidateAndReauth,
      );

  Future<dynamic> postCardPay(
    String url,
    Map<String, dynamic> payload, {
    bool isRetry = false,
  }) async {
    if (_getOpenId() == null || _getCachedInfo() == null) {
      await _ensureAuthenticated(force: isRetry);
    }
    return _buildGateway().postCardPay(url, payload, isRetry: isRetry);
  }

  Future<String> getAlipayForm(double amount) =>
      _buildGateway().getAlipayForm(amount);

  Future<WeChatRechargeOrder> createWeChatOrder(double amount) =>
      _buildGateway().createWeChatOrder(amount);

  Future<String?> getWeChatDeepLink(String mwebUrl) =>
      _buildGateway().getWeChatDeepLink(mwebUrl);

  Future<WeChatPayStatusResult> queryWeChatPayStatus({
    required String partnerjourno,
    required String returnurl,
  }) =>
      _buildGateway().queryWeChatPayStatus(
        partnerjourno: partnerjourno,
        returnurl: returnurl,
      );

  Future<Map<String, dynamic>> queryOrderStatus(String paycode) =>
      _buildGateway().queryOrderStatus(paycode);
}
