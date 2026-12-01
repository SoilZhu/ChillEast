import '../models/campus_card_models.dart';

/// Pure-Dart gateway interface for campus card balance, payment code, and recharge.
abstract interface class CampusCardGateway {
  /// Currently authenticated OpenID for `fin-serv.hunau.edu.cn`, if any.
  String? get openid;

  /// Latest cached [CampusCardInfo], if any.
  CampusCardInfo? get cachedInfo;

  /// Loads persisted card info from the host [KeyValueStore] if available.
  Future<CampusCardInfo?> getStoredCardInfo();

  /// Clears in-memory and persisted card session state.
  Future<void> clearSession();

  /// Fetches the virtual campus card payment code (QR base64 + paycode).
  Future<CampusCardPaymentCode> fetchPaymentCode({bool forceRefresh = false});

  /// Fetches card account info (name, idserial, balance).
  Future<CampusCardInfo> fetchRechargeInfo({bool forceRefresh = false});

  /// Submits an Alipay recharge request and returns the redirect HTML form.
  Future<String> getAlipayForm(double amount);

  /// Submits a WeChat recharge request and returns the H5 order info.
  Future<WeChatRechargeOrder> createWeChatOrder(double amount);

  /// Extracts `weixin://wap/pay?...` deep link from a WeChat H5 pay URL.
  Future<String?> getWeChatDeepLink(String mwebUrl);

  /// Polls WeChat H5 recharge order status.
  Future<WeChatPayStatusResult> queryWeChatPayStatus({
    required String partnerjourno,
    required String returnurl,
  });

  /// Queries virtual card payment code order status.
  Future<Map<String, dynamic>> queryOrderStatus(String paycode);

  /// Returns the campus card home URL (authenticated if [openid] is available).
  String getCampusCardHomeUrl();
}
