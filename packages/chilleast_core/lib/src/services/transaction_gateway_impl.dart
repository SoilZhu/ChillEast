import 'package:dio/dio.dart';

import '../contracts/campus_exception.dart';
import '../contracts/host_ports.dart';
import '../contracts/transaction_gateway.dart';
import '../crypto/dkyw_crypto.dart';
import '../models/transaction_models.dart';

/// Pure-Dart implementation of [TransactionGateway] talking to
/// `fin-serv.hunau.edu.cn/selftrade/queryCardSelfTradeList`.
class TransactionGatewayImpl implements TransactionGateway {
  TransactionGatewayImpl({
    required Dio dio,
    required ElectricitySessionDelegate sessionDelegate,
    CampusLogger? logger,
    String baseUrl = defaultBaseUrl,
    String userAgent = defaultUserAgent,
  })  : _dio = dio,
        _sessionDelegate = sessionDelegate,
        _logger = logger,
        _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
        _userAgent = userAgent;

  static const String defaultBaseUrl = 'https://fin-serv.hunau.edu.cn';
  static const String defaultUserAgent =
      'Mozilla/5.0 (Linux; Android 16; MEIZU 20 Build/BQ2A.251110.001-BP2A.250605.031.A3; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/147.0.7727.55 Mobile Safari/537.36 (device:MEIZU 20) Language/zh_CN com.chaoxing.mobile.hunannongyedaxue/ChaoXingStudy_1000257_5.3_android_phone_53_234 (Kalimdor)';

  static const _sessionExpiredMarkers = [
    'openid无效',
    '页面丢失',
    '未登录',
    '会话过期',
    '资源受限',
  ];

  final Dio _dio;
  final ElectricitySessionDelegate _sessionDelegate;
  final CampusLogger? _logger;
  final String _baseUrl;
  final String _userAgent;

  String _queryPageUrl(String openid) =>
      '$_baseUrl/selftrade/openQueryCardSelfTrade?openid=$openid&displayflag=1&id=4';

  Future<String?> _ensureAuthenticated({bool force = false}) async {
    final openid = await _sessionDelegate.ensureAuthenticated(force: force);
    if (openid == null || openid.isEmpty) return null;

    try {
      await _dio.get<dynamic>(
        _queryPageUrl(openid),
        options: Options(
          headers: {'User-Agent': _userAgent},
        ),
      );
    } catch (e) {
      _logger?.call(
        CampusLogLevel.warning,
        'openQueryCardSelfTrade initial call failed: $e',
      );
    }

    return openid;
  }

  @override
  Future<List<TransactionRecord>> queryTransactions({
    required String beginDate,
    required String endDate,
    required String tradeType,
  }) =>
      _queryTransactionsInternal(
        beginDate: beginDate,
        endDate: endDate,
        tradeType: tradeType,
        isRetry: false,
      );

  Future<List<TransactionRecord>> _queryTransactionsInternal({
    required String beginDate,
    required String endDate,
    required String tradeType,
    required bool isRetry,
  }) async {
    final openid = await _ensureAuthenticated(force: isRetry);
    if (openid == null) {
      throw const AuthorizationException('授权失败');
    }

    final payload = <String, dynamic>{
      'beginDate': beginDate,
      'endDate': endDate,
      'tradeType': tradeType,
      'openid': openid,
    };

    final response = await _dio.post<dynamic>(
      '$_baseUrl/selftrade/queryCardSelfTradeList',
      queryParameters: {
        'openid': openid,
        'connect_redirect': '1',
      },
      data: {'datajson': DkywCrypto.encryptPayload(payload)},
      options: Options(
        headers: {
          'User-Agent': _userAgent,
          'Referer': _queryPageUrl(openid),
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
        return _queryTransactionsInternal(
          beginDate: beginDate,
          endDate: endDate,
          tradeType: tradeType,
          isRetry: true,
        );
      }

      if (resData['success'] == true) {
        final resultData = resData['resultData'];
        List<dynamic> list;
        if (resultData is List) {
          list = resultData;
        } else if (resultData is Map) {
          final nested = resultData.values.whereType<List>().firstOrNull;
          if (nested == null) return const [];
          list = nested;
        } else {
          return const [];
        }
        return list
            .whereType<Map>()
            .map((e) =>
                TransactionRecord.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      throw CampusException(msg.isNotEmpty ? msg : '查询流水失败');
    }

    if (!isRetry) {
      final raw = response.data.toString();
      if (raw.contains('cas/login') ||
          raw.contains('统一身份认证') ||
          raw.contains('资源受限') ||
          raw.contains('页面丢失')) {
        return _queryTransactionsInternal(
          beginDate: beginDate,
          endDate: endDate,
          tradeType: tradeType,
          isRetry: true,
        );
      }
    }

    throw const UpstreamChangedException('查询流水失败：响应格式异常');
  }
}
