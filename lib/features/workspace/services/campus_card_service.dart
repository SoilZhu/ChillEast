import 'dart:async';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/network/cookie_manager.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/single_flight_session_coordinator.dart';
import '../../../../core/utils/app_logger.dart';
import 'campus_card_auth_helper.dart';
import 'campus_card_recharge_helper.dart';

export 'package:chilleast_core/chilleast_core.dart'
    show
        PaymentMethod,
        CampusCardInfo,
        WeChatRechargeOrder,
        WeChatPayStatusResult;

final campusCardServiceProvider = Provider((ref) => CampusCardService(
      dioClient: ref.watch(dioClientProvider),
      cookieManager: ref.watch(appCookieManagerProvider),
    ));

class CampusCardService {
  final _logger = AppLogger.instance;
  final DioClient _dioClient;
  final AppCookieManager _cookieManager;

  CampusCardService({
    DioClient? dioClient,
    AppCookieManager? cookieManager,
  })  : _dioClient = dioClient ?? DioClient(),
        _cookieManager = cookieManager ?? AppCookieManager();

  Dio get _dio => _dioClient.dio;

  late final CampusCardAuthHelper _authHelper = CampusCardAuthHelper(
    dioProvider: () => _dio,
    cookieManager: _cookieManager,
  );

  late final CampusCardRechargeHelper _rechargeHelper =
      CampusCardRechargeHelper(
    dioProvider: () => _dio,
    getOpenId: () => _openid,
    getCachedInfo: () => _cachedInfo,
    ensureAuthenticated: ensureCardPayAuthenticated,
    invalidateAndReauth: () async {
      _openid = null;
      await _authHelper.clearDomainCookies();
      await ensureCardPayAuthenticated(force: true);
    },
  );

  late final SingleFlightSessionCoordinator _sessionCoordinator =
      SingleFlightSessionCoordinator(
    establishSession: ({required bool force}) async {
      if (force) {
        _openid = null;
        await _authHelper.clearDomainCookies();
      }
      if (_openid == null) {
        final authResult = await authenticate();
        if (authResult == null) {
          throw Exception('授权失败');
        }
      }
    },
    onInvalidate: () {
      _openid = null;
    },
  );

  String? _openid;
  String? get openid => _openid;

  CampusCardInfo? _cachedInfo;
  CampusCardInfo? get cachedInfo => _cachedInfo;

  Future<CampusCardInfo?> getStoredCardInfo() async {
    if (_cachedInfo != null) {
      if (_openid == null &&
          _cachedInfo?.openid != null &&
          _cachedInfo!.openid!.isNotEmpty) {
        _openid = _cachedInfo!.openid;
      }
      return _cachedInfo;
    }
    final stored = await _authHelper.loadStoredCardInfo();
    if (stored != null) {
      _cachedInfo = stored;
      if (_openid == null &&
          _cachedInfo?.openid != null &&
          _cachedInfo!.openid!.isNotEmpty) {
        _openid = _cachedInfo!.openid;
      }
      return _cachedInfo;
    }
    return null;
  }

  /// 登出时清空会话缓存与持久化信息
  Future<void> clearSession() async {
    _sessionCoordinator.reset();
    _cachedInfo = null;
    _openid = null;
    _cachedPaymentCode = null;
    _paymentCodeFetchedAt = null;
    _pendingRechargeInfoFuture = null;
    await _authHelper.clearStoredCardInfo();
  }

  // 付款码缓存：服务端 60s 刷新一次，这里 55s TTL，命中则秒开，
  // 后台再静默刷新（stale-while-revalidate）。
  Map<String, dynamic>? _cachedPaymentCode;
  DateTime? _paymentCodeFetchedAt;
  static const _paymentCodeTtl = Duration(seconds: 55);

  /// 55s 内有效的付款码缓存，命中可直接渲染首帧
  Map<String, dynamic>? getCachedPaymentCode() {
    final cache = _cachedPaymentCode;
    final at = _paymentCodeFetchedAt;
    if (cache == null || at == null) return null;
    if (DateTime.now().difference(at) > _paymentCodeTtl) return null;
    if (cache['openid'] != _openid) return null;
    return cache;
  }

  /// 缓存剩余有效秒数（用于恢复倒计时，避免旧码显示满 60s）
  int paymentCodeRemainingSeconds() {
    final at = _paymentCodeFetchedAt;
    if (_cachedPaymentCode == null || at == null) return 0;
    return (60 - DateTime.now().difference(at).inSeconds).clamp(0, 60);
  }

  /// 授权并获取 OpenID（纯 HTTP，不再使用 WebView）
  ///
  /// 对齐 `debug/付款码/finserv授权.har`：整条链是纯 302 跳转，不需要执行 JS：
  /// `auth.chaoxing/authorize -> homecx/openCXOAuthPage -> homeCX/openHomePage?openid=..`。
  /// Dio 跟随跳转即可拿到 `openid`，会话 Cookie 由 Dio CookieJar 自动沉淀。
  /// 落到 `errorPage`（资源受限/页面丢失）即判失败，不提取上面的旧 openid。
  Future<String?> authenticate() async {
    final openid = await _authHelper.authenticate();
    if (openid != null && openid.isNotEmpty) {
      _openid = openid;
    }
    return openid;
  }

  /// 获取付款码详情 (Base64 和 PayCode)
  ///
  /// [forceRefresh] 为 true 时跳过 55s 缓存（倒计时归零、手动点码刷新、
  /// 支付完成后重拉走这条）；首进页面传 false 以便缓存秒开。
  Future<Map<String, dynamic>> fetchPaymentCode(
      {bool isRetry = false, bool forceRefresh = false}) async {
    final justAuthenticated = _openid == null;
    if (justAuthenticated) {
      await _sessionCoordinator.ensureSession(force: isRetry);
      try {
        await _dio.get(
          'https://fin-serv.hunau.edu.cn/homeCX/openHomePage?openid=$_openid&usertype=2',
          options: Options(
            headers: {'User-Agent': AppConstants.campusCardUA},
            responseType: ResponseType.plain,
            validateStatus: (status) => status != null && status < 500,
          ),
        );
      } catch (e) {
        _logger.w('⚠️ Session warmup failed (non-fatal): $e');
      }
    }

    if (!isRetry && !forceRefresh) {
      final cached = getCachedPaymentCode();
      if (cached != null) {
        _logger.d('⚡ Payment code served from cache');
        return cached;
      }
    }

    final url =
        'https://fin-serv.hunau.edu.cn/virtualcard/openVirtualcard?openid=$_openid&displayflag=1&id=27';
    _logger.i('📡 Fetching payment code from: $url (Retry: $isRetry)');

    try {
      final response = await _dio.get(
        url,
        options: Options(
          headers: {
            'User-Agent': AppConstants.campusCardUA,
            'Referer':
                'https://fin-serv.hunau.edu.cn/homeCX/openHomePage?openid=$_openid&usertype=2',
          },
          responseType: ResponseType.plain,
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      if (response.statusCode == 200 && response.data != null) {
        final html = response.data.toString();
        final landedOnErrorPage =
            response.realUri.path.contains('errorPage');
        final isResourceLimited =
            html.contains('资源受限') || html.contains('页面丢失');

        if (CampusCardParser.isErrorOrExpiredHtml(
          html,
          realUri: response.realUri,
          requiredMarker: 'id="qrcode"',
        )) {
          _logger.w(
              '⚠️ Session expired or error page detected in fetchPaymentCode: ${isResourceLimited ? '资源受限' : landedOnErrorPage ? 'errorPage:${response.realUri}' : '会话过期'}');
          if (!isRetry) {
            _openid = null;
            _cachedPaymentCode = null;
            _paymentCodeFetchedAt = null;
            await _authHelper.clearDomainCookies();
            return fetchPaymentCode(isRetry: true);
          }
          if (isResourceLimited || landedOnErrorPage) {
            throw Exception('资源受限，页面丢失，请稍后重试');
          }
        }

        final parsed = CampusCardParser.parsePaymentCodeHtml(html);
        if (parsed.infoText != null) {
          _parseAndCacheInfo(parsed.infoText!);
        } else {
          _logger.d('🔍 Standard info text not found, trying deep scan...');
          _deepScanInfo(html);
        }

        if (parsed.qrBase64 == null || parsed.paycode == null) {
          _logger.e('❌ Failed to parse QR code or paycode from HTML');
          if (!isRetry) {
            _openid = null;
            _cachedPaymentCode = null;
            _paymentCodeFetchedAt = null;
            return fetchPaymentCode(isRetry: true);
          }
          throw Exception('解析付款码页面失败');
        }

        final result = {
          'qrBase64': parsed.qrBase64,
          'paycode': parsed.paycode,
          'info': parsed.infoText ?? _cachedInfo?.toString(),
          'openid': _openid,
        };
        _cachedPaymentCode = result;
        _paymentCodeFetchedAt = DateTime.now();
        return result;
      }

      throw Exception('网络请求失败: ${response.statusCode}');
    } catch (e) {
      _logger.e('❌ fetchPaymentCode error: $e');
      if (!isRetry && e.toString().contains('Exception')) {
        _logger.i('🔄 Retrying fetchPaymentCode due to error...');
        _openid = null;
        return fetchPaymentCode(isRetry: true);
      }
      rethrow;
    }
  }

  void _parseAndCacheInfo(String infoText) {
    final parsed = CampusCardParser.parseInfoText(infoText, openid: _openid);
    if (parsed != null) {
      _cachedInfo = parsed;
      _authHelper.persistCardInfo(parsed);
      _logger.i('✅ Parsed Card Info: $_cachedInfo');
    } else {
      _logger.w('⚠️ Regex did not match info text: $infoText');
    }
  }

  void _deepScanInfo(String html) {
    final scanned = CampusCardParser.deepScanInfo(
      html,
      openid: _openid,
      fallbackBalance: _cachedInfo?.balance,
    );
    if (scanned != null) {
      _cachedInfo = scanned;
      _authHelper.persistCardInfo(scanned);
      _logger.i('✅ Deep scan success: $_cachedInfo');
    }
  }

  Future<CampusCardInfo>? _pendingRechargeInfoFuture;

  /// 获取校园卡充值页信息（对齐付款码页面的实时余额刷新方式）
  Future<CampusCardInfo> fetchRechargeInfo(
      {bool isRetry = false, bool forceRefresh = false}) async {
    if (_pendingRechargeInfoFuture != null && !isRetry && !forceRefresh) {
      return _pendingRechargeInfoFuture!;
    }
    final future = _fetchRechargeInfoInternal(
        isRetry: isRetry, forceRefresh: forceRefresh);
    _pendingRechargeInfoFuture = future;
    try {
      return await future;
    } finally {
      _pendingRechargeInfoFuture = null;
    }
  }

  Future<CampusCardInfo> _fetchRechargeInfoInternal(
      {bool isRetry = false, bool forceRefresh = false}) async {
    try {
      await fetchPaymentCode(isRetry: isRetry, forceRefresh: forceRefresh);
      if (_cachedInfo != null) {
        return _cachedInfo!;
      }
    } catch (e) {
      _logger.w(
          '⚠️ fetchPaymentCode in fetchRechargeInfo error, fallback to openCardPay: $e');
    }

    if (_openid == null) {
      await _sessionCoordinator.ensureSession(force: isRetry);
    }

    final url =
        'https://fin-serv.hunau.edu.cn/cardpay/openCardPay?openid=$_openid&displayflag=1&id=28';

    try {
      final response = await _dio.get(
        url,
        options: Options(
          headers: {
            'User-Agent': AppConstants.campusCardUA,
            'Referer':
                'https://fin-serv.hunau.edu.cn/homeCX/openHomePage?openid=$_openid&usertype=2',
          },
          responseType: ResponseType.plain,
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      if (response.statusCode == 200 && response.data != null) {
        final html = response.data.toString();

        if (CampusCardParser.isErrorOrExpiredHtml(
          html,
          requiredMarker: 'idserial',
        )) {
          _logger.w(
              '⚠️ Session expired or error page detected in fetchRechargeInfo: ${html.contains('资源受限') ? '资源受限' : '会话过期'}');
          if (!isRetry) {
            _openid = null;
            await _authHelper.clearDomainCookies();
            return fetchRechargeInfo(isRetry: true);
          }
        }

        final parsed = CampusCardParser.parsePaymentCodeHtml(html);
        if (parsed.infoText != null) {
          _parseAndCacheInfo(parsed.infoText!);
        }

        if (_cachedInfo == null ||
            _cachedInfo!.balance == '0.00' ||
            _cachedInfo!.balance.isEmpty) {
          _logger.d('📡 Performing deep scan for balance...');
          _deepScanInfo(html);
        }

        if (_cachedInfo == null ||
            _cachedInfo!.balance == '0.00' ||
            _cachedInfo!.balance.isEmpty) {
          _logger.w('⚠️ Balance still missing, trying openHomePage...');
          final homeResponse = await _dio.get(
            'https://fin-serv.hunau.edu.cn/homeCX/openHomePage?openid=$_openid&usertype=2',
            options: Options(
              headers: {'User-Agent': AppConstants.campusCardUA},
              responseType: ResponseType.plain,
              validateStatus: (status) => status != null && status < 500,
            ),
          );
          if (homeResponse.data != null) {
            _deepScanInfo(homeResponse.data.toString());
          }
        }

        if (_cachedInfo == null ||
            _cachedInfo!.balance == '0.00' ||
            _cachedInfo!.balance.isEmpty) {
          _logger.w('⚠️ Trying openVirtualcard as last resort...');
          await fetchPaymentCode(isRetry: isRetry);
        }

        if (_cachedInfo == null) {
          if (!isRetry) {
            _openid = null;
            return fetchRechargeInfo(isRetry: true);
          }
          throw Exception('无法获取卡片信息');
        }

        return _cachedInfo!;
      }
      throw Exception('网络请求失败: ${response.statusCode}');
    } catch (e) {
      _logger.e('❌ fetchRechargeInfo error: $e');
      if (!isRetry) {
        _openid = null;
        return fetchRechargeInfo(isRetry: true);
      }
      rethrow;
    }
  }

  /// 初始化校园卡充值环境 (确保 OpenID、Cookie 和 openCardPay 会话，对齐电费充值做法)
  Future<String?> ensureCardPayAuthenticated({bool force = false}) async {
    if (force || _openid == null || _cachedInfo == null) {
      await fetchRechargeInfo(isRetry: force);
    }

    final openid = _openid;
    if (openid == null) return null;

    try {
      final response = await _dio.get(
        'https://fin-serv.hunau.edu.cn/cardpay/openCardPay',
        queryParameters: {
          'openid': openid,
          'displayflag': '1',
          'id': '28',
        },
        options: Options(
          headers: {
            'User-Agent': AppConstants.campusCardUA,
            'Referer':
                'https://fin-serv.hunau.edu.cn/homeCX/openHomePage?openid=$openid&usertype=2',
          },
          responseType: ResponseType.plain,
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      if (response.statusCode == 200 && response.data != null) {
        final html = response.data.toString();
        if (_cachedInfo == null ||
            _cachedInfo!.balance.isEmpty ||
            _cachedInfo!.balance == '0.00') {
          _deepScanInfo(html);
        }
      }
    } catch (e) {
      _logger.w('⚠️ openCardPay initial call failed: $e');
    }

    return openid;
  }

  /// 提交充值请求，获取支付宝跳转表单 (对齐 HAR 中 userlastbind + transferFromAlipay2Card)
  Future<String> getAlipayForm(double amount) =>
      _rechargeHelper.getAlipayForm(amount);

  /// 提交微信充值请求，获取微信充值订单信息 (含 mweb_url 等) (对齐 HAR 中 userlastbind + transferFromWx2Card)
  Future<WeChatRechargeOrder> createWeChatOrder(double amount) =>
      _rechargeHelper.createWeChatOrder(amount);

  /// 从微信 H5 支付页 (mweb_url) 中提取 weixin://wap/pay?... 唤醒链接
  Future<String?> getWeChatDeepLink(String mwebUrl) =>
      _rechargeHelper.getWeChatDeepLink(mwebUrl);

  /// 查询微信充值订单状态 (HAR 中 queryWxWapPayStatus)
  Future<WeChatPayStatusResult> queryWeChatPayStatus({
    required String partnerjourno,
    required String returnurl,
  }) =>
      _rechargeHelper.queryWeChatPayStatus(
        partnerjourno: partnerjourno,
        returnurl: returnurl,
      );

  /// 查询订单状态
  Future<Map<String, dynamic>> queryOrderStatus(String paycode) =>
      _rechargeHelper.queryOrderStatus(paycode);

  String getCampusCardHomeUrl() {
    if (_openid == null) return AppConstants.campusCardUrl;
    return 'https://fin-serv.hunau.edu.cn/homeCX/openHomePage?openid=$_openid&usertype=2';
  }
}
