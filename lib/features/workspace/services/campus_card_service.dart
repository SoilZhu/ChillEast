import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/adapters/host_ports_adapters.dart';
import '../../../../core/constants/app_constants.dart';

export 'package:chilleast_core/chilleast_core.dart'
    show
        PaymentMethod,
        CampusCardInfo,
        WeChatRechargeOrder,
        WeChatPayStatusResult;

final campusCardServiceProvider = Provider((ref) {
  final api = ref.watch(campusApiProvider);
  return CampusCardService(
    gateway: api.campusCard,
    dio: api.sessionDio.dio,
  );
});

/// 校园卡服务（委托给 `chilleast_core` 的 [CampusCardGateway]）。
class CampusCardService {
  static const String defaultHomeUrl =
      'https://fin-serv.hunau.edu.cn/homeCX/openHomePage';

  final CampusCardGateway? _gatewayCache;
  final Dio? _dio;

  static const Duration _paymentCodeTtl = Duration(seconds: 55);
  Map<String, dynamic>? _cachedPaymentCode;
  DateTime? _paymentCodeFetchedAt;

  CampusCardService({CampusCardGateway? gateway, Dio? dio})
      : _gatewayCache = gateway,
        _dio = dio;

  CampusCardGateway get gateway =>
      _gatewayCache ??
      (throw StateError(
        'CampusCardService requires an injected CampusCardGateway',
      ));

  String? get openid => _gatewayCache?.openid;

  CampusCardInfo? get cachedInfo => _gatewayCache?.cachedInfo;

  Future<CampusCardInfo?> getStoredCardInfo() =>
      _gatewayCache?.getStoredCardInfo() ?? Future.value(null);

  Future<void> clearSession() {
    _cachedPaymentCode = null;
    _paymentCodeFetchedAt = null;
    return _gatewayCache?.clearSession() ?? Future.value();
  }

  Map<String, dynamic>? getCachedPaymentCode() {
    final cache = _cachedPaymentCode;
    final at = _paymentCodeFetchedAt;
    if (cache == null || at == null) return null;
    if (DateTime.now().difference(at) > _paymentCodeTtl) return null;
    if (cache['openid'] != openid) return null;
    return cache;
  }

  int paymentCodeRemainingSeconds() {
    final at = _paymentCodeFetchedAt;
    if (_cachedPaymentCode == null || at == null) return 0;
    return (60 - DateTime.now().difference(at).inSeconds).clamp(0, 60);
  }

  Future<String?> authenticate() async {
    final gw = gateway;
    if (gw is CampusCardGatewayImpl) {
      return gw.ensureAuthenticated();
    }
    await gw.fetchRechargeInfo();
    return gw.openid;
  }

  Future<Map<String, dynamic>> fetchPaymentCode({
    bool isRetry = false,
    bool forceRefresh = false,
  }) async {
    final refresh = forceRefresh || isRetry;
    if (!refresh) {
      final cached = getCachedPaymentCode();
      if (cached != null) return cached;
    }
    final code = await gateway.fetchPaymentCode(forceRefresh: refresh);
    final result = <String, dynamic>{
      'qrBase64': code.qrBase64,
      'paycode': code.paycode,
      'info': code.info,
      'infoText': code.info,
      'openid': code.openid ?? openid,
    };
    _cachedPaymentCode = result;
    _paymentCodeFetchedAt = DateTime.now();
    return result;
  }

  Future<CampusCardInfo> fetchRechargeInfo({
    bool isRetry = false,
    bool forceRefresh = false,
  }) =>
      gateway.fetchRechargeInfo(forceRefresh: forceRefresh || isRetry);

  Future<String?> ensureCardPayAuthenticated({bool force = false}) async {
    final gw = gateway;
    if (gw is CampusCardGatewayImpl) {
      return gw.ensureAuthenticated(force: force);
    }
    await gw.fetchRechargeInfo(forceRefresh: force);
    return gw.openid;
  }

  Future<String> getAlipayForm(double amount) => gateway.getAlipayForm(amount);

  Future<WeChatRechargeOrder> createWeChatOrder(double amount) =>
      gateway.createWeChatOrder(amount);

  Future<String?> getWeChatDeepLink(String mwebUrl) =>
      gateway.getWeChatDeepLink(mwebUrl);

  Future<WeChatPayStatusResult> queryWeChatPayStatus({
    required String partnerjourno,
    required String returnurl,
  }) =>
      gateway.queryWeChatPayStatus(
        partnerjourno: partnerjourno,
        returnurl: returnurl,
      );

  Future<Map<String, dynamic>> queryOrderStatus(String paycode) =>
      gateway.queryOrderStatus(paycode);

  String getCampusCardHomeUrl() {
    final currentOpenId = openid;
    if (currentOpenId == null) {
      return 'https://fin-serv.hunau.edu.cn/homeCX/openHomePage';
    }
    return 'https://fin-serv.hunau.edu.cn/homeCX/openHomePage?openid=$currentOpenId&usertype=2';
  }

  /// Builds the `fin-serv.hunau.edu.cn` third-party SSO redirect URL that
  /// launches the Wanxiao keychain (`keychainV4`) mini-app.
  String? getKeychainUrl() {
    final currentOpenId = openid;
    if (currentOpenId == null || currentOpenId.isEmpty) {
      return null;
    }
    return Uri.https(
      'fin-serv.hunau.edu.cn',
      '/thirdredirect/thirdurl',
      <String, String>{
        'redirecturi': 'https://hub.17wanxiao.com/bsacs/dklight.action',
        'openid': currentOpenId,
        'displayflag': '1',
        'state': 'bjdk_nhnydxbjdysc',
        'id': '2023052610260001',
      },
    ).toString();
  }

  /// Resolves the `fin-serv.hunau.edu.cn/thirdredirect/thirdurl` 302 redirect
  /// using the required Chaoxing Study User-Agent so the WebView can start
  /// directly on `hub.17wanxiao.com/bsacs/dklight.action` with a Wanxiao UA.
  ///
  /// Retries once with forced re-authentication if a cached `openid` is stale
  /// and does not redirect to `17wanxiao.com`.
  Future<String?> resolveKeychainEntryUrl({
    Dio? dio,
    bool isRetry = false,
  }) async {
    if (openid == null || openid!.isEmpty || isRetry) {
      await ensureCardPayAuthenticated(force: isRetry);
    }
    final thirdUrl = getKeychainUrl();
    if (thirdUrl == null) return null;
    final client = dio ?? _dio;
    if (client == null) return thirdUrl;

    try {
      final response = await client.get<String>(
        thirdUrl,
        options: Options(
          followRedirects: false,
          validateStatus: (status) => status != null && status < 400,
          headers: const <String, String>{
            'User-Agent': AppConstants.campusCardUA,
          },
        ),
      );
      final location = response.headers.value('location');
      if (location != null && location.isNotEmpty) {
        final resolved = Uri.parse(thirdUrl).resolve(location);
        if (resolved.host.endsWith('17wanxiao.com')) {
          return resolved.toString();
        }
      }
      if (!isRetry) {
        return resolveKeychainEntryUrl(dio: client, isRetry: true);
      }
      return null;
    } on DioException {
      if (!isRetry) {
        return resolveKeychainEntryUrl(dio: client, isRetry: true);
      }
      return null;
    }
  }
}
