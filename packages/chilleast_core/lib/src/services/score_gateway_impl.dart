import 'package:dio/dio.dart';
import '../contracts/academic_gateways.dart';
import '../contracts/campus_exception.dart';
import '../contracts/host_ports.dart';
import '../models/score_model.dart';
import '../parsers/score_parser.dart';

/// Pure-Dart implementation of [ScoreGateway] talking to YDJWXT.
class ScoreGatewayImpl implements ScoreGateway {
  ScoreGatewayImpl({
    required Dio dio,
    required YdjwxtTokenDelegate tokenDelegate,
    CampusLogger? logger,
    String semesterListUrl = defaultSemesterListUrl,
    String scoreUrl = defaultScoreUrl,
    String userAgent = defaultUserAgent,
  })  : _dio = dio,
        _tokenDelegate = tokenDelegate,
        _logger = logger,
        _semesterListUrl = semesterListUrl,
        _scoreUrl = scoreUrl,
        _userAgent = userAgent;

  static const String defaultSemesterListUrl =
      'https://ydjwxt.hunau.edu.cn/njwhd/semesterList';
  static const String defaultScoreUrl =
      'https://ydjwxt.hunau.edu.cn/njwhd/student/termGPA';
  static const String defaultUserAgent =
      'Mozilla/5.0 (Linux; Android 16; MEIZU 20 Build/BQ2A.251110.001-BP2A.250605.031.A3; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/147.0.7727.55 Mobile Safari/537.36 (device:MEIZU 20) Language/zh_CN com.chaoxing.mobile.hunannongyedaxue/ChaoXingStudy_1000257_5.3_android_phone_53_234 (Kalimdor)';

  final Dio _dio;
  final YdjwxtTokenDelegate _tokenDelegate;
  final CampusLogger? _logger;
  final String _semesterListUrl;
  final String _scoreUrl;
  final String _userAgent;

  void _log(CampusLogLevel level, String message) {
    _logger?.call(level, message);
  }

  Map<String, String> _buildHeaders(String token) => {
        'token': token,
        'User-Agent': _userAgent,
        'Referer': 'https://ydjwxt.hunau.edu.cn/hnnydx/',
        'Accept': 'application/json, text/plain, */*',
        'Origin': 'https://ydjwxt.hunau.edu.cn',
        'Content-Type': 'application/json',
      };

  @override
  Future<List<SemesterModel>> fetchSemesterList() =>
      _fetchSemesterListInternal(isRetry: false);

  Future<List<SemesterModel>> _fetchSemesterListInternal({
    required bool isRetry,
  }) async {
    try {
      final token = await _tokenDelegate.getToken(forceRefresh: isRetry);
      _log(CampusLogLevel.info, 'Fetching semester list from YDJWXT...');

      final response = await _dio.post<dynamic>(
        _semesterListUrl,
        options: Options(headers: _buildHeaders(token)),
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;
        if (data is Map) {
          final map = data.cast<String, dynamic>();
          final code = map['code']?.toString();
          final msg = map['Msg']?.toString();
          if (code == '1') {
            final list = map['data'] as List<dynamic>? ?? const [];
            return ScoreParser.parseSemesterList(list);
          } else if (!isRetry && ScoreParser.isAuthError(code, msg)) {
            _log(
              CampusLogLevel.warning,
              'Token expired in semesterList, retrying with fresh token...',
            );
            return _fetchSemesterListInternal(isRetry: true);
          } else {
            throw CampusException(msg ?? '获取学期列表失败', code: code);
          }
        }
      }

      throw NetworkFailureException('获取学期列表失败: HTTP ${response.statusCode}');
    } on DioException catch (e, st) {
      if (!isRetry &&
          (e.response?.statusCode == 401 || e.response?.statusCode == 403)) {
        _log(
          CampusLogLevel.warning,
          'HTTP ${e.response?.statusCode} in semesterList, retrying...',
        );
        return _fetchSemesterListInternal(isRetry: true);
      }
      throw NetworkFailureException(
        '获取学期列表失败: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }

  @override
  Future<List<ScoreModel>> fetchScores({required String semester}) =>
      _fetchScoresInternal(semester: semester, isRetry: false);

  Future<List<ScoreModel>> _fetchScoresInternal({
    required String semester,
    required bool isRetry,
  }) async {
    try {
      final token = await _tokenDelegate.getToken(forceRefresh: isRetry);
      _log(CampusLogLevel.info, 'Fetching scores for semester=$semester...');

      final response = await _dio.post<dynamic>(
        _scoreUrl,
        queryParameters: {'semester': semester, 'type': '1'},
        options: Options(headers: _buildHeaders(token)),
      );

      if (response.statusCode == 200 && response.data != null) {
        final data = response.data;
        if (data is Map) {
          final map = data.cast<String, dynamic>();
          final code = map['code']?.toString();
          final msg = map['Msg']?.toString();
          if (code == '1') {
            final rawList = map['data'] as List<dynamic>? ?? const [];
            return ScoreParser.parseScoreList(rawList);
          } else if (!isRetry && ScoreParser.isAuthError(code, msg)) {
            _log(
              CampusLogLevel.warning,
              'Token expired in fetchScores, retrying with fresh token...',
            );
            return _fetchScoresInternal(semester: semester, isRetry: true);
          } else {
            throw CampusException(msg ?? '获取成绩失败', code: code);
          }
        }
      }

      throw NetworkFailureException('获取成绩失败: HTTP ${response.statusCode}');
    } on DioException catch (e, st) {
      if (!isRetry &&
          (e.response?.statusCode == 401 || e.response?.statusCode == 403)) {
        _log(
          CampusLogLevel.warning,
          'HTTP ${e.response?.statusCode} in fetchScores, retrying...',
        );
        return _fetchScoresInternal(semester: semester, isRetry: true);
      }
      throw NetworkFailureException(
        '获取成绩失败: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }
}
