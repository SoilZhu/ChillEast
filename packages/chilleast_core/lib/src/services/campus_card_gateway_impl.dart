import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import '../contracts/campus_card_gateway.dart';
import '../contracts/campus_exception.dart';
import '../contracts/host_ports.dart';
import '../crypto/dkyw_crypto.dart';
import '../models/campus_card_models.dart';
import '../parsers/campus_card_parser.dart';
import '_single_flight.dart';

/// Pure-Dart implementation of [CampusCardGateway] and [ElectricitySessionDelegate].
class CampusCardGatewayImpl
    implements CampusCardGateway, ElectricitySessionDelegate {
  CampusCardGatewayImpl({
    required Dio dio,
    required KeyValueStore keyValueStore,
    CampusLogger? logger,
    Future<void> Function()? clearDomainCookies,
    String authEntryUrl = defaultAuthEntryUrl,
    String baseUrl = defaultBaseUrl,
    String userAgent = defaultUserAgent,
  })  : _dio = dio,
        _store = keyValueStore,
        _logger = logger,
        _clearDomainCookies = clearDomainCookies,
        _authEntryUrl = authEntryUrl,
        _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
        _userAgent = userAgent;

  static const String cardInfoStorageKey = 'cached_campus_card_info';
  static const String defaultBaseUrl = 'https://fin-serv.hunau.edu.cn';
  static const String defaultAuthEntryUrl =
      'https://auth.chaoxing.com/connect/oauth2/authorize?appid=5f1cdbd2506748a8a1d7cbe737e40d32&redirect_uri=http%3A%2F%2Ffin-serv.hunau.edu.cn%2Fhomecx%2FopenCXOAuthPage%3Furltype%3D1%26appId%3D5f1cdbd2506748a8a1d7cbe737e40d32%26appKey%3D8VT2Ov83Vv12M8ZC%26uid%3D22073114%26fidEnc%3Da915b52ee0aa18ad%26mappId%3D4556968%26formid%3Dnull&response_type=code&scope=snsapi_base&state=128516';
  static const String defaultUserAgent =
      'Mozilla/5.0 (Linux; Android 16; MEIZU 20 Build/BQ2A.251110.001-BP2A.250605.031.A3; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/147.0.7727.55 Mobile Safari/537.36 (device:MEIZU 20) Language/zh_CN com.chaoxing.mobile.hunannongyedaxue/ChaoXingStudy_1000257_5.3_android_phone_53_234 (Kalimdor)';

  static const _paymentCodeTtl = Duration(seconds: 55);
  static const _sessionExpiredMarkers = [
    'openid无效',
    '页面丢失',
    '未登录',
    '会话过期',
    '资源受限',
  ];

  final Dio _dio;
  final KeyValueStore _store;
  final CampusLogger? _logger;
  final Future<void> Function()? _clearDomainCookies;
  final String _authEntryUrl;
  final String _baseUrl;
  final String _userAgent;

  String? _openid;
  CampusCardInfo? _cachedInfo;
  CampusCardPaymentCode? _cachedPaymentCode;
  DateTime? _paymentCodeFetchedAt;
  Future<CampusCardInfo>? _pendingRechargeInfoFuture;

  late final SingleFlightCoordinator _sessionCoordinator =
      SingleFlightCoordinator(
    establishSession: ({required bool force}) async {
      if (force) {
        _openid = null;
        await _clearCookiesSafe();
      }
      if (_openid == null) {
        final authResult = await authenticate();
        if (authResult == null) {
          throw const AuthorizationException('授权失败');
        }
      }
    },
    onInvalidate: () {
      _openid = null;
    },
  );

  @override
  String? get openid => _openid;

  @override
  String? get idserial => _cachedInfo?.idserial;

  @override
  CampusCardInfo? get cachedInfo => _cachedInfo;

  void _log(CampusLogLevel level, String message) {
    _logger?.call(level, message);
  }

  Future<void> _clearCookiesSafe() async {
    try {
      await _clearDomainCookies?.call();
    } catch (e) {
      _log(CampusLogLevel.warning, 'Failed to clear fin-serv cookies: $e');
    }
  }

  Future<void> _persistCardInfo(CampusCardInfo info) async {
    try {
      await _store.setString(cardInfoStorageKey, jsonEncode(info.toJson()));
    } catch (e) {
      _log(CampusLogLevel.warning, 'Failed to persist campus card info: $e');
    }
  }

  @override
  Future<CampusCardInfo?> getStoredCardInfo() async {
    if (_cachedInfo != null) {
      if (_openid == null &&
          _cachedInfo?.openid != null &&
          _cachedInfo!.openid!.isNotEmpty) {
        _openid = _cachedInfo!.openid;
      }
      return _cachedInfo;
    }
    try {
      final str = await _store.getString(cardInfoStorageKey);
      if (str != null && str.isNotEmpty) {
        final data = jsonDecode(str);
        if (data is Map) {
          _cachedInfo =
              CampusCardInfo.fromJson(Map<String, dynamic>.from(data));
          if (_openid == null &&
              _cachedInfo?.openid != null &&
              _cachedInfo!.openid!.isNotEmpty) {
            _openid = _cachedInfo!.openid;
          }
          return _cachedInfo;
        }
      }
    } catch (e) {
      _log(CampusLogLevel.warning, 'Failed to load stored card info: $e');
    }
    return null;
  }

  @override
  Future<void> clearSession() async {
    _sessionCoordinator.reset();
    _cachedInfo = null;
    _openid = null;
    _cachedPaymentCode = null;
    _paymentCodeFetchedAt = null;
    _pendingRechargeInfoFuture = null;
    try {
      await _store.remove(cardInfoStorageKey);
    } catch (e) {
      _log(CampusLogLevel.warning, 'Failed to clear campus card storage: $e');
    }
  }

  /// Returns cached payment code if still within 55s TTL for current openid.
  CampusCardPaymentCode? getCachedPaymentCode() {
    final cache = _cachedPaymentCode;
    final at = _paymentCodeFetchedAt;
    if (cache == null || at == null) return null;
    if (DateTime.now().difference(at) > _paymentCodeTtl) return null;
    if (cache.openid != _openid) return null;
    return cache;
  }

  /// Remaining seconds before the cached payment code expires.
  int paymentCodeRemainingSeconds() {
    final at = _paymentCodeFetchedAt;
    if (_cachedPaymentCode == null || at == null) return 0;
    return (60 - DateTime.now().difference(at).inSeconds).clamp(0, 60);
  }

  /// Authenticates via Chaoxing OAuth 302 redirect chain and extracts OpenID.
  Future<String?> authenticate() async {
    _log(CampusLogLevel.info, 'Starting HTTP authentication for Campus Card');
    try {
      String? url = _authEntryUrl;
      String? referer;
      Response<dynamic>? lastResponse;
      for (var step = 0; step < 10 && url != null; step++) {
        final response = await _dio.get<dynamic>(
          url,
          options: Options(
            headers: {
              'User-Agent': _userAgent,
              'Accept':
                  'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,image/apng,*/*;q=0.8,application/signed-exchange;v=b3;q=0.7',
              'Accept-Language': 'zh-CN,zh;q=0.9',
              'Upgrade-Insecure-Requests': '1',
              if (referer != null) 'Referer': referer,
            },
            followRedirects: false,
            maxRedirects: 0,
            responseType: ResponseType.plain,
            validateStatus: (status) => status != null && status < 500,
          ),
        );
        final status = response.statusCode ?? 0;
        final location = response.headers.value('location') ?? '';
        lastResponse = response;
        if (status >= 300 && status < 400 && location.isNotEmpty) {
          referer = url;
          url = Uri.parse(url).resolve(location).toString();
          if (url.contains('errorPage')) {
            _log(CampusLogLevel.warning,
                'HTTP auth hit errorPage at step $step: $url');
            return null;
          }
          continue;
        }
        url = null;
      }

      final finalUri = lastResponse?.realUri ?? Uri();
      final body = lastResponse?.data?.toString() ?? '';

      if (CampusCardParser.isErrorOrExpiredHtml(body, realUri: finalUri)) {
        _log(CampusLogLevel.warning, 'HTTP auth landed on errorPage');
        return null;
      }

      final openid = CampusCardParser.extractOpenId(body, finalUri);
      if (openid != null && openid.isNotEmpty) {
        _openid = openid;
        return openid;
      }
      return null;
    } catch (e) {
      _log(CampusLogLevel.warning, 'HTTP auth error: $e');
      return null;
    }
  }

  @override
  Future<CampusCardPaymentCode> fetchPaymentCode({
    bool forceRefresh = false,
  }) =>
      _fetchPaymentCodeInternal(isRetry: false, forceRefresh: forceRefresh);

  Future<CampusCardPaymentCode> _fetchPaymentCodeInternal({
    bool isRetry = false,
    bool forceRefresh = false,
  }) async {
    final justAuthenticated = _openid == null;
    if (justAuthenticated) {
      await _sessionCoordinator.ensureSession(force: isRetry);
      try {
        await _dio.get<dynamic>(
          '$_baseUrl/homeCX/openHomePage?openid=$_openid&usertype=2',
          options: Options(
            headers: {'User-Agent': _userAgent},
            responseType: ResponseType.plain,
            validateStatus: (status) => status != null && status < 500,
          ),
        );
      } catch (e) {
        _log(CampusLogLevel.warning, 'Session warmup failed (non-fatal): $e');
      }
    }

    if (!isRetry && !forceRefresh) {
      final cached = getCachedPaymentCode();
      if (cached != null) return cached;
    }

    final url =
        '$_baseUrl/virtualcard/openVirtualcard?openid=$_openid&displayflag=1&id=27';

    try {
      final response = await _dio.get<dynamic>(
        url,
        options: Options(
          headers: {
            'User-Agent': _userAgent,
            'Referer':
                '$_baseUrl/homeCX/openHomePage?openid=$_openid&usertype=2',
          },
          responseType: ResponseType.plain,
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      if (response.statusCode == 200 && response.data != null) {
        final html = response.data.toString();
        final landedOnErrorPage = response.realUri.path.contains('errorPage');
        final isResourceLimited =
            html.contains('资源受限') || html.contains('页面丢失');

        if (CampusCardParser.isErrorOrExpiredHtml(
          html,
          realUri: response.realUri,
          requiredMarker: 'id="qrcode"',
        )) {
          if (!isRetry) {
            _openid = null;
            _cachedPaymentCode = null;
            _paymentCodeFetchedAt = null;
            await _clearCookiesSafe();
            return _fetchPaymentCodeInternal(
                isRetry: true, forceRefresh: forceRefresh);
          }
          if (isResourceLimited || landedOnErrorPage) {
            throw const SessionExpiredException('资源受限，页面丢失，请稍后重试');
          }
        }

        final parsed = CampusCardParser.parsePaymentCodeHtml(html);
        if (parsed.infoText != null) {
          _parseAndCacheInfo(parsed.infoText!);
        } else {
          _deepScanInfo(html);
        }

        if (parsed.qrBase64 == null || parsed.paycode == null) {
          if (!isRetry) {
            _openid = null;
            _cachedPaymentCode = null;
            _paymentCodeFetchedAt = null;
            return _fetchPaymentCodeInternal(
                isRetry: true, forceRefresh: forceRefresh);
          }
          throw const UpstreamChangedException('解析付款码页面失败');
        }

        final result = CampusCardPaymentCode(
          qrBase64: parsed.qrBase64!,
          paycode: parsed.paycode!,
          info: parsed.infoText ?? _cachedInfo?.toString(),
          openid: _openid,
        );
        _cachedPaymentCode = result;
        _paymentCodeFetchedAt = DateTime.now();
        return result;
      }

      throw NetworkFailureException('网络请求失败: ${response.statusCode}');
    } on DioException catch (e, st) {
      if (!isRetry) {
        _openid = null;
        return _fetchPaymentCodeInternal(
            isRetry: true, forceRefresh: forceRefresh);
      }
      throw NetworkFailureException(
        '网络请求失败: ${e.message}',
        null,
        e,
        st,
      );
    } catch (e) {
      if (e is CampusException) rethrow;
      if (!isRetry) {
        _openid = null;
        return _fetchPaymentCodeInternal(
            isRetry: true, forceRefresh: forceRefresh);
      }
      rethrow;
    }
  }

  void _parseAndCacheInfo(String infoText) {
    final parsed = CampusCardParser.parseInfoText(infoText, openid: _openid);
    if (parsed != null) {
      _cachedInfo = parsed;
      _persistCardInfo(parsed);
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
      _persistCardInfo(scanned);
    }
  }

  @override
  Future<CampusCardInfo> fetchRechargeInfo({bool forceRefresh = false}) {
    if (_pendingRechargeInfoFuture != null && !forceRefresh) {
      return _pendingRechargeInfoFuture!;
    }
    final future = _fetchRechargeInfoInternal(
        isRetry: false, forceRefresh: forceRefresh);
    _pendingRechargeInfoFuture = future;
    return future.whenComplete(() => _pendingRechargeInfoFuture = null);
  }

  Future<CampusCardInfo> _fetchRechargeInfoInternal({
    bool isRetry = false,
    bool forceRefresh = false,
  }) async {
    try {
      await _fetchPaymentCodeInternal(
          isRetry: isRetry, forceRefresh: forceRefresh);
      if (_cachedInfo != null) {
        return _cachedInfo!;
      }
    } catch (e) {
      _log(CampusLogLevel.warning,
          'fetchPaymentCode in fetchRechargeInfo failed, fallback to openCardPay: $e');
    }

    if (_openid == null) {
      await _sessionCoordinator.ensureSession(force: isRetry);
    }

    final url =
        '$_baseUrl/cardpay/openCardPay?openid=$_openid&displayflag=1&id=28';

    try {
      final response = await _dio.get<dynamic>(
        url,
        options: Options(
          headers: {
            'User-Agent': _userAgent,
            'Referer':
                '$_baseUrl/homeCX/openHomePage?openid=$_openid&usertype=2',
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
          if (!isRetry) {
            _openid = null;
            await _clearCookiesSafe();
            return _fetchRechargeInfoInternal(
                isRetry: true, forceRefresh: forceRefresh);
          }
          throw const SessionExpiredException('校园卡会话已过期');
        }

        final parsed = CampusCardParser.parsePaymentCodeHtml(html);
        if (parsed.infoText != null) {
          _parseAndCacheInfo(parsed.infoText!);
        }

        if (_cachedInfo == null ||
            _cachedInfo!.balance == '0.00' ||
            _cachedInfo!.balance.isEmpty) {
          _deepScanInfo(html);
        }

        if (_cachedInfo == null ||
            _cachedInfo!.balance == '0.00' ||
            _cachedInfo!.balance.isEmpty) {
          final homeResponse = await _dio.get<dynamic>(
            '$_baseUrl/homeCX/openHomePage?openid=$_openid&usertype=2',
            options: Options(
              headers: {'User-Agent': _userAgent},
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
          await _fetchPaymentCodeInternal(isRetry: isRetry);
        }

        if (_cachedInfo == null) {
          if (!isRetry) {
            _openid = null;
            return _fetchRechargeInfoInternal(
                isRetry: true, forceRefresh: forceRefresh);
          }
          throw const UpstreamChangedException('无法获取卡片信息');
        }

        return _cachedInfo!;
      }
      throw NetworkFailureException('网络请求失败: ${response.statusCode}');
    } on DioException catch (e, st) {
      if (!isRetry) {
        _openid = null;
        return _fetchRechargeInfoInternal(
            isRetry: true, forceRefresh: forceRefresh);
      }
      throw NetworkFailureException('网络请求失败: ${e.message}', null, e, st);
    } catch (e) {
      if (e is CampusException) rethrow;
      if (!isRetry) {
        _openid = null;
        return _fetchRechargeInfoInternal(
            isRetry: true, forceRefresh: forceRefresh);
      }
      rethrow;
    }
  }

  /// Implements [ElectricitySessionDelegate.ensureAuthenticated] and ensures
  /// `openCardPay` session is primed.
  @override
  Future<String?> ensureAuthenticated({bool force = false}) =>
      ensureCardPayAuthenticated(force: force);

  Future<String?> ensureCardPayAuthenticated({bool force = false}) async {
    if (force || _openid == null || _cachedInfo == null) {
      await _fetchRechargeInfoInternal(isRetry: force, forceRefresh: force);
    }

    final currentOpenid = _openid;
    if (currentOpenid == null) return null;

    try {
      final response = await _dio.get<dynamic>(
        '$_baseUrl/cardpay/openCardPay',
        queryParameters: {
          'openid': currentOpenid,
          'displayflag': '1',
          'id': '28',
        },
        options: Options(
          headers: {
            'User-Agent': _userAgent,
            'Referer':
                '$_baseUrl/homeCX/openHomePage?openid=$currentOpenid&usertype=2',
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
      _log(CampusLogLevel.warning, 'openCardPay initial call failed: $e');
    }

    return currentOpenid;
  }

  Future<dynamic> postCardPay(
    String url,
    Map<String, dynamic> payload, {
    bool isRetry = false,
  }) =>
      _postCardPay(url, payload, isRetry: isRetry);

  Future<dynamic> _postCardPay(
    String url,
    Map<String, dynamic> payload, {
    bool isRetry = false,
  }) async {
    if (_openid == null || _cachedInfo == null) {
      await ensureCardPayAuthenticated(force: isRetry);
    }
    final currentOpenid = _openid;
    if (currentOpenid == null) {
      throw const AuthorizationException('未授权 (OpenID 为空)');
    }

    final encryptedDatajson = DkywCrypto.encryptPayload(payload);

    final response = await _dio.post<dynamic>(
      url,
      queryParameters: {
        'openid': currentOpenid,
        'connect_redirect': '1',
      },
      data: {'datajson': encryptedDatajson},
      options: Options(
        headers: {
          'User-Agent': _userAgent,
          'Referer':
              '$_baseUrl/cardpay/openCardPay?openid=$currentOpenid&displayflag=1&id=28',
          'X-Requested-With': 'XMLHttpRequest',
          'Content-Type': 'application/json',
          'Accept': 'application/json, text/javascript, */*; q=0.01',
        },
      ),
    );

    final resData = DkywCrypto.decryptServerResponse(response.data);
    if (resData is Map) {
      final msg = (resData['message'] ?? resData['msg'] ?? '').toString();
      if (!isRetry && _sessionExpiredMarkers.any(msg.contains)) {
        _openid = null;
        await _clearCookiesSafe();
        await ensureCardPayAuthenticated(force: true);
        return _postCardPay(url, payload, isRetry: true);
      }
    }
    return resData;
  }

  @override
  Future<String> getAlipayForm(double amount) async {
    await ensureCardPayAuthenticated();
    final info = _cachedInfo;
    if (info == null) {
      throw const AuthorizationException('未获取到校园卡信息');
    }

    final amountStr = CampusCardParser.formatAmount(amount);

    try {
      await _postCardPay(
        '$_baseUrl/myaccount/userlastbind',
        {
          'payinfo': {'cardpayWay': '4'},
          'idserial': info.idserial,
        },
      );
    } catch (e) {
      _log(CampusLogLevel.warning, 'userlastbind failed (non-fatal): $e');
    }

    final data = await _postCardPay(
      '$_baseUrl/alipay/transferFromAlipay2Card',
      {
        'txamt': amountStr,
        'payWay': '4',
        'openid': _openid,
        'idserial': info.idserial,
      },
    );

    return CampusCardParser.parseAlipayFormResponse(data);
  }

  @override
  Future<WeChatRechargeOrder> createWeChatOrder(double amount) async {
    await ensureCardPayAuthenticated();
    final info = _cachedInfo;
    if (info == null) {
      throw const AuthorizationException('未获取到校园卡信息');
    }

    final amountStr = CampusCardParser.formatAmount(amount);

    try {
      await _postCardPay(
        '$_baseUrl/myaccount/userlastbind',
        {
          'payinfo': {'cardpayWay': '1'},
          'idserial': info.idserial,
        },
      );
    } catch (e) {
      _log(CampusLogLevel.warning, 'userlastbind failed (non-fatal): $e');
    }

    final data = await _postCardPay(
      '$_baseUrl/wxpay/transferFromWx2Card',
      {
        'txamt': amountStr,
        'payWay': '1',
        'openid': _openid,
        'idserial': info.idserial,
        'tradetype': 'WAP',
      },
    );

    return CampusCardParser.parseWeChatOrderResponse(data);
  }

  @override
  Future<String?> getWeChatDeepLink(String mwebUrl) async {
    try {
      final response = await _dio.get<dynamic>(
        mwebUrl,
        options: Options(
          headers: {
            'Referer': '$_baseUrl/',
            'User-Agent': _userAgent,
            'Accept':
                'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,image/apng,*/*;q=0.8',
            'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.8',
          },
          responseType: ResponseType.plain,
        ),
      );
      if (response.statusCode == 200 && response.data != null) {
        return CampusCardParser.extractWeChatDeepLink(response.data.toString());
      }
    } catch (e) {
      _log(CampusLogLevel.warning, 'getWeChatDeepLink error: $e');
    }
    return null;
  }

  @override
  Future<WeChatPayStatusResult> queryWeChatPayStatus({
    required String partnerjourno,
    required String returnurl,
  }) async {
    final currentOpenid = _openid;
    if (currentOpenid == null) {
      throw const AuthorizationException('未授权 (OpenID 为空)');
    }

    try {
      final response = await _dio.get<dynamic>(
        '$_baseUrl/wxpay/queryWxWapPayStatus',
        queryParameters: {
          'partnerjourno': partnerjourno,
          'openid': currentOpenid,
          'returnurl': returnurl,
        },
        options: Options(
          headers: {
            'User-Agent': _userAgent,
            'Referer':
                '$_baseUrl/cardpay/openCardPay?openid=$currentOpenid',
          },
          responseType: ResponseType.plain,
          validateStatus: (status) => status != null && status < 400,
        ),
      );

      final location = response.headers.value('location') ?? '';
      final realPath = response.realUri.path;
      final body = response.data.toString();

      return CampusCardParser.parseWeChatPayStatus(
        location: location,
        realPath: realPath,
        body: body,
      );
    } catch (e) {
      return WeChatPayStatusResult(
        isSuccess: false,
        isPending: true,
        message: e.toString(),
      );
    }
  }

  @override
  Future<Map<String, dynamic>> queryOrderStatus(String paycode) async {
    final currentOpenid = _openid;
    if (currentOpenid == null) {
      throw const AuthorizationException('未授权 (OpenID 为空)');
    }

    final payload = {'paycode': paycode, 'openid': currentOpenid};
    final response = await _dio.get<dynamic>(
      '$_baseUrl/virtualcard/queryOrderStatus',
      queryParameters: {
        'openid': currentOpenid,
        'connect_redirect': '1',
        'datajson': DkywCrypto.encryptPayload(payload),
      },
      options: Options(
        headers: {
          'User-Agent': _userAgent,
          'X-Requested-With': 'XMLHttpRequest',
          'Accept': 'application/json, text/javascript, */*; q=0.01',
          'Referer':
              '$_baseUrl/virtualcard/openVirtualcard?openid=$currentOpenid&displayflag=1&id=27',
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
      throw const UpstreamChangedException('查询状态失败：响应格式异常');
    }

    throw NetworkFailureException('查询状态失败: ${response.statusCode}');
  }

  @override
  String getCampusCardHomeUrl() {
    if (_openid == null) return _authEntryUrl;
    return '$_baseUrl/homeCX/openHomePage?openid=$_openid&usertype=2';
  }
}
