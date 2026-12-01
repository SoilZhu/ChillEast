import 'dart:convert';

import 'package:dio/dio.dart';

import '../contracts/campus_exception.dart';
import '../contracts/dormitory_gateway.dart';
import '../contracts/host_ports.dart';
import '../models/dormitory_models.dart';
import '../parsers/dormitory_parser.dart';

/// Pure-Dart implementation of [DormitoryGateway] talking to `gy.hunau.edu.cn`.
class DormitoryGatewayImpl implements DormitoryGateway {
  DormitoryGatewayImpl({
    required Dio dio,
    required KeyValueStore keyValueStore,
    CampusLogger? logger,
    String baseUrl = defaultBaseUrl,
    String oauthUrl = defaultOAuthUrl,
    String userAgent = defaultUserAgent,
  })  : _dio = dio,
        _store = keyValueStore,
        _logger = logger,
        _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
        _oauthUrl = oauthUrl,
        _userAgent = userAgent;

  static const String cacheKey = 'cached_dormitory_info_v1';
  static const int _maxRedirects = 10;
  static const String defaultBaseUrl = 'https://gy.hunau.edu.cn';
  static const String defaultOAuthUrl =
      'https://auth.chaoxing.com/connect/oauth2/authorize?appid=38dd1e4799a442628765c36f825e9a31&redirect_uri=https%3A%2F%2Fgy.hunau.edu.cn%2Fapp%2Fcontent%2Fmain%2Fsitemap%3FappId%3D38dd1e4799a442628765c36f825e9a31%26appKey%3DYnh108tM4EO5412U%26uid%3D22073114%26fidEnc%3Da915b52ee0aa18ad%26mappId%3D7710759%26formid%3D&response_type=code&scope=snsapi_base&state=128516';
  static const String defaultUserAgent =
      'Mozilla/5.0 (Linux; Android 16; MEIZU 20 Build/BQ2A.251110.001-BP2A.250605.031.A3; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/147.0.7727.55 Mobile Safari/537.36 (device:MEIZU 20) Language/zh_CN com.chaoxing.mobile.hunannongyedaxue/ChaoXingStudy_1000257_5.3_android_phone_53_234 (Kalimdor)';

  final Dio _dio;
  final KeyValueStore _store;
  final CampusLogger? _logger;
  final String _baseUrl;
  final String _oauthUrl;
  final String _userAgent;

  String get _bedUrl => '$_baseUrl/wap/menu/gygl/ssap/client/stu/wyDorm';
  String get _welcomeUrl => '$_baseUrl/wap/main/welcome';

  bool _isRedirect(int? status) =>
      status == 301 ||
      status == 302 ||
      status == 303 ||
      status == 307 ||
      status == 308;

  @override
  Future<DormitoryInfo?> getCachedDormitoryInfo() async {
    try {
      final jsonStr = await _store.getString(cacheKey);
      if (jsonStr == null || jsonStr.isEmpty) return null;
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      return DormitoryInfo.fromJson(map);
    } catch (e) {
      _logger?.call(
        CampusLogLevel.warning,
        'Failed to load cached dormitory info: $e',
      );
      return null;
    }
  }

  @override
  Future<void> saveCachedDormitoryInfo(DormitoryInfo info) async {
    try {
      await _store.setString(cacheKey, jsonEncode(info.toJson()));
    } catch (e) {
      _logger?.call(
        CampusLogLevel.warning,
        'Failed to save dormitory info cache: $e',
      );
    }
  }

  @override
  Future<void> clearCache() async {
    try {
      await _store.remove(cacheKey);
    } catch (_) {}
  }

  /// Executes Chaoxing OAuth -> `gy.hunau.edu.cn` session establishment.
  Future<bool> authenticate() async {
    try {
      String? currentUrl = _oauthUrl;
      String? referer;

      for (var hop = 0; hop < _maxRedirects && currentUrl != null; hop++) {
        final response = await _dio.get<dynamic>(
          currentUrl,
          options: Options(
            headers: {
              'User-Agent': _userAgent,
              'Accept':
                  'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,image/apng,*/*;q=0.8,application/signed-exchange;v=b3;q=0.7',
              'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.8',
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
        final bodyStr = response.data?.toString() ?? '';

        if (hop == 0 &&
            status == 200 &&
            (bodyStr.contains('passport2') || bodyStr.contains('login'))) {
          throw const SessionExpiredException('超星统一认证已过期，请重新登录');
        }

        if (_isRedirect(status) && location.isNotEmpty) {
          referer = currentUrl;
          var nextUri = Uri.parse(currentUrl).resolve(location);
          if (nextUri.scheme == 'http' && nextUri.host == 'gy.hunau.edu.cn') {
            nextUri = nextUri.replace(scheme: 'https');
          }
          currentUrl = nextUri.toString();
          continue;
        }

        if (status == 200) {
          break;
        }

        currentUrl = null;
      }

      return true;
    } on CampusException {
      rethrow;
    } on DioException catch (e, st) {
      throw NetworkFailureException('宿舍平台认证失败: ${e.message}', null, e, st);
    } catch (e, st) {
      throw NetworkFailureException('宿舍平台认证失败: $e', null, e, st);
    }
  }

  @override
  Future<DormitoryInfo> fetchDormitoryInfo({bool forceRefresh = false}) async {
    if (!forceRefresh) {
      try {
        final res = await _requestBedHtml();
        final html = res.data?.toString() ?? '';
        if (DormitoryParser.isBedHtmlValid(res.statusCode ?? 0, html)) {
          final info = DormitoryParser.parseHtml(html);
          await saveCachedDormitoryInfo(info);
          return info;
        }
      } catch (e) {
        _logger?.call(
          CampusLogLevel.debug,
          'Direct dormitory fetch failed, will authenticate: $e',
        );
      }
    }

    await authenticate();

    final res = await _requestBedHtml();
    final html = res.data?.toString() ?? '';
    if (!DormitoryParser.isBedHtmlValid(res.statusCode ?? 0, html)) {
      throw const UpstreamChangedException('未能获取到宿舍床位信息，页面返回异常');
    }

    final info = DormitoryParser.parseHtml(html);
    await saveCachedDormitoryInfo(info);
    return info;
  }

  Future<Response<dynamic>> _requestBedHtml() async {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final url = '$_bedUrl?_t_s_=$timestamp';
    return _dio.get<dynamic>(
      url,
      options: Options(
        headers: {
          'User-Agent': _userAgent,
          'Accept':
              'text/html,application/xhtml+xml,application/xml;q=0.9,image/avif,image/webp,*/*;q=0.8',
          'Accept-Language': 'zh-CN,zh;q=0.9,en;q=0.8',
          'Referer': _welcomeUrl,
        },
        followRedirects: false,
        validateStatus: (status) => status != null && status < 500,
        responseType: ResponseType.plain,
      ),
    );
  }
}
