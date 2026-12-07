import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/adapters/host_ports_adapters.dart';
import '../../../../core/network/cookie_manager.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/local_key_value_store.dart';
import 'campus_card_auth_helper.dart';

export 'package:chilleast_core/chilleast_core.dart'
    show
        PaymentMethod,
        CampusCardInfo,
        WeChatRechargeOrder,
        WeChatPayStatusResult;

final campusCardServiceProvider = Provider((ref) => CampusCardService(
      gateway: ref.watch(campusApiProvider).campusCard,
      keyValueStore: ref.watch(keyValueStoreProvider),
    ));

/// 校园卡服务（委托给 `chilleast_core` 的 [CampusCardGatewayImpl]）。
class CampusCardService {
  final DioClient _dioClient;
  final AppCookieManager _cookieManager;
  final KeyValueStore _keyValueStore;
  CampusCardGateway? _gatewayCache;
  CampusCardGateway? _storageGatewayCache;

  static const Duration _paymentCodeTtl = Duration(seconds: 55);
  Map<String, dynamic>? _cachedPaymentCode;
  DateTime? _paymentCodeFetchedAt;

  CampusCardService({
    DioClient? dioClient,
    AppCookieManager? cookieManager,
    KeyValueStore? keyValueStore,
    CampusCardGateway? gateway,
  })  : _dioClient = dioClient ?? DioClient(),
        _cookieManager = cookieManager ?? AppCookieManager(),
        _keyValueStore = keyValueStore ??
            const LocalKeyValueStoreAdapter(SharedPreferencesKeyValueStore()),
        _gatewayCache = gateway;

  CampusCardGateway _buildGateway(Dio dio) => CampusCardGatewayImpl(
        dio: dio,
        keyValueStore: _keyValueStore,
        logger: appCampusLogger,
        clearDomainCookies: () => CampusCardAuthHelper(
          dioProvider: () => _dioClient.dio,
          cookieManager: _cookieManager,
        ).clearDomainCookies(),
      );

  CampusCardGateway get gateway =>
      _gatewayCache ??= _buildGateway(_dioClient.dio);

  // Persistence-only callers (e.g. CampusCardCacheNotifier, logout cleanup,
  // widget tests) must not fail when DioClient has not been initialized.
  CampusCardGateway get _storageGateway =>
      _gatewayCache ?? (_storageGatewayCache ??= _buildGateway(Dio()));

  String? get openid => _gatewayCache?.openid;

  CampusCardInfo? get cachedInfo => _gatewayCache?.cachedInfo;

  Future<CampusCardInfo?> getStoredCardInfo() =>
      _storageGateway.getStoredCardInfo();

  Future<void> clearSession() {
    _cachedPaymentCode = null;
    _paymentCodeFetchedAt = null;
    return _storageGateway.clearSession();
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
}
