import 'dart:convert';

import 'package:dio/dio.dart';

import '../contracts/campus_exception.dart';
import '../contracts/sunshine_gateway.dart';
import '../models/sunshine_models.dart';
import '../parsers/sunshine_parser.dart';
import '_single_flight.dart';

/// Pure-Dart implementation of [SunshineGateway] talking to `sun.hunau.edu.cn`.
class SunshineGatewayImpl implements SunshineGateway {
  SunshineGatewayImpl({
    required Dio dio,
    Future<void> Function()? reauthenticate,
    String baseUrl = defaultBaseUrl,
    String authorizationUrl = defaultAuthorizationUrl,
  })  : _dio = dio,
        _reauthenticate = reauthenticate,
        _baseUrl = baseUrl.endsWith('/')
            ? baseUrl.substring(0, baseUrl.length - 1)
            : baseUrl,
        _authorizationUrl = authorizationUrl;

  static const String defaultBaseUrl = 'https://sun.hunau.edu.cn';
  static const String defaultAuthorizationUrl =
      'https://sso.hunau.edu.cn/cas/oauth2.0/authorize?response_type=code&client_secret=trusfort&client_id=yg1000002&redirect_uri=http://sun.hunau.edu.cn/OAuthLogin.aspx';

  final Dio _dio;
  final Future<void> Function()? _reauthenticate;
  final String _baseUrl;
  final String _authorizationUrl;

  late final SingleFlightCoordinator _sessionCoordinator =
      SingleFlightCoordinator(
    establishSession: ({required bool force}) async {
      if (force) {
        final reauthenticate = _reauthenticate;
        if (reauthenticate != null) {
          try {
            await reauthenticate();
          } catch (e, st) {
            throw SessionExpiredException(
              '统一认证已过期，请返回个人中心重新登录',
              null,
              e,
              st,
            );
          }
        }
      }
      await _authorize();
    },
  );

  Options get _options => Options(
        responseType: ResponseType.plain,
        contentType: Headers.formUrlEncodedContentType,
        headers: {
          'Referer': '$_baseUrl/form.aspx?type=2',
          'X-Requested-With': 'XMLHttpRequest',
        },
        responseDecoder: _decodeGbk,
      );

  String _decodeGbk(
    List<int> responseBytes,
    RequestOptions options,
    ResponseBody responseBody,
  ) =>
      SunshineParser.decodeGbkBytes(responseBytes);

  Map<String, dynamic> _object(Response<dynamic> response) {
    if (response.statusCode != 200) {
      throw const CampusException('阳光服务暂时不可用，请稍后重试');
    }
    try {
      final data =
          response.data is String ? jsonDecode(response.data as String) : response.data;
      if (data is Map<String, dynamic>) return data;
      if (data is Map) return Map<String, dynamic>.from(data);
    } catch (_) {}
    throw const UpstreamChangedException('未能读取阳光服务数据，请检查登录状态后重试');
  }

  List<Map<String, dynamic>> _rows(Response<dynamic> response) {
    final rows = _object(response)['rows'];
    if (rows is! List || rows.any((row) => row is! Map)) {
      throw const UpstreamChangedException('阳光服务返回的数据格式异常');
    }
    return rows
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  @override
  Future<SunshineStatistics> fetchStatistics() async {
    final response = await _dio.post<dynamic>(
      '$_baseUrl/AJAX/index.ashx',
      queryParameters: {'AFlag': 'Statistics'},
      options: _options,
    );
    return SunshineStatistics.fromJson(_object(response));
  }

  @override
  Future<List<SunshineLetter>> fetchLetters() async {
    final response = await _dio.post<dynamic>(
      '$_baseUrl/AJAX/index.ashx',
      data: {'AFlag': 'Suggestion'},
      options: _options,
    );
    return _rows(response).map(SunshineLetter.fromJson).toList();
  }

  @override
  Future<SunshineTicketDetail> fetchTicketDetail(String id) async {
    final response = await _dio.post<dynamic>(
      '$_baseUrl/AJAX/form.ashx',
      data: {'AFlag': 'Detail', 'ID': id},
      options: _options,
    );
    final rows = _rows(response);
    if (rows.isEmpty) {
      throw const CampusException('未找到诉求工单详情');
    }
    return SunshineTicketDetail.fromJson(rows.first, id: id);
  }

  Future<SunshineIdentity?> _fetchIdentity() async {
    for (var attempt = 0; attempt < 2; attempt++) {
      try {
        final response = await _dio.get<dynamic>(
          '$_baseUrl/form.aspx',
          queryParameters: {'type': '2'},
          options: Options(
            responseType: ResponseType.plain,
            receiveTimeout: const Duration(seconds: 30),
            followRedirects: false,
            validateStatus: (status) => status != null && status < 500,
            persistentConnection: false,
            headers: const {'Connection': 'close'},
            responseDecoder: _decodeGbk,
          ),
        );
        if (response.statusCode != 200) return null;
        return SunshineIdentity.fromHtml(response.data.toString());
      } on DioException catch (error, st) {
        final retryable = error.type == DioExceptionType.receiveTimeout ||
            error.type == DioExceptionType.connectionTimeout ||
            error.type == DioExceptionType.connectionError;
        if (!retryable) rethrow;
        if (attempt == 1) {
          throw NetworkFailureException(
            '阳光服务表单响应超时，请稍后重试',
            null,
            error,
            st,
          );
        }
        await Future<void>.delayed(const Duration(milliseconds: 400));
      }
    }
    return null;
  }

  Future<void> _authorize() async {
    var currentUri = Uri.parse(_authorizationUrl);
    final baseHost = Uri.parse(_baseUrl).host;
    for (var i = 0; i < 8; i++) {
      final response = await _dio.get<dynamic>(
        currentUri.toString(),
        options: Options(
          responseType: ResponseType.plain,
          followRedirects: false,
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      final location = response.headers.value('location');
      if (location == null || location.isEmpty) break;

      var nextUri = currentUri.resolve(location);
      if (nextUri.scheme == 'http' && nextUri.host == baseHost) {
        nextUri = nextUri.replace(scheme: 'https');
      }
      if (nextUri == currentUri) break;
      currentUri = nextUri;
    }
  }

  @override
  Future<SunshineFormData> fetchForm() async {
    var identity = await _fetchIdentity();
    if (identity == null) {
      await _sessionCoordinator.ensureSession();
      identity = await _fetchIdentity();
    }
    if (identity == null && _reauthenticate != null) {
      await _sessionCoordinator.ensureSession(force: true);
      identity = await _fetchIdentity();
    }
    if (identity == null) {
      throw const SessionExpiredException('阳光服务登录已失效，请返回个人中心重新登录后重试');
    }

    final response = await _dio.post<dynamic>(
      '$_baseUrl/AJAX/form.ashx',
      data: {'AFlag': 'LoadCompany'},
      options: _options,
    );
    final departments = _rows(response)
        .map(SunshineDepartment.fromJson)
        .where((item) => item.code.isNotEmpty && item.name.isNotEmpty)
        .toList();
    if (departments.isEmpty) {
      throw const UpstreamChangedException('暂无可用受理单位，请稍后重试');
    }
    return SunshineFormData(identity, departments);
  }

  @override
  Future<String> submit({
    required SunshineIdentity identity,
    required SunshineDepartment department,
    required String type,
    required String title,
    required String content,
    required String phone,
    required String email,
    required String finishTime,
  }) async {
    final response = await _dio.post<dynamic>(
      '$_baseUrl/AJAX/form.ashx',
      queryParameters: {'AFlag': 'insert'},
      data: SunshineParser.encodeGbkForm({
        'type1': type,
        'depid': department.code,
        'depname': department.name,
        'title': title.trim(),
        'content': content.trim(),
        'username': identity.name,
        'telphone': phone.trim(),
        'email': email.trim(),
        'finishtime': finishTime,
        'captchas': '',
        'CardCode': identity.cardCode,
      }),
      options: _options.copyWith(followRedirects: false),
    );
    if (response.statusCode != 200) return 'unknown';
    final result = response.data.toString().trim();
    return ['1', '2', 'errer'].contains(result) ? result : 'unknown';
  }
}
