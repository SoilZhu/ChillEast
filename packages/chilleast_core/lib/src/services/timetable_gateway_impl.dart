import 'package:dio/dio.dart';
import '../contracts/academic_gateways.dart';
import '../contracts/campus_exception.dart';
import '../contracts/host_ports.dart';
import '../models/course_model.dart';
import '../models/timetable_models.dart';
import '../parsers/ydjwxt_json_parser.dart';

/// Pure-Dart implementation of [TimetableGateway] talking to YDJWXT.
class TimetableGatewayImpl implements TimetableGateway {
  TimetableGatewayImpl({
    required Dio dio,
    required YdjwxtTokenDelegate tokenDelegate,
    CampusLogger? logger,
    String apiUrl = defaultApiUrl,
    String userAgent = defaultUserAgent,
  })  : _dio = dio,
        _tokenDelegate = tokenDelegate,
        _logger = logger,
        _apiUrl = apiUrl,
        _userAgent = userAgent;

  static const String defaultApiUrl =
      'https://ydjwxt.hunau.edu.cn/njwhd/student/curriculum';
  static const String defaultUserAgent =
      'Mozilla/5.0 (Linux; Android 16; MEIZU 20 Build/BQ2A.251110.001-BP2A.250605.031.A3; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/147.0.7727.55 Mobile Safari/537.36 (device:MEIZU 20) Language/zh_CN com.chaoxing.mobile.hunannongyedaxue/ChaoXingStudy_1000257_5.3_android_phone_53_234 (Kalimdor)';

  final Dio _dio;
  final YdjwxtTokenDelegate _tokenDelegate;
  final CampusLogger? _logger;
  final String _apiUrl;
  final String _userAgent;

  void _log(CampusLogLevel level, String message) {
    _logger?.call(level, message);
  }

  @override
  Future<Map<String, dynamic>> fetchRawWeekJson(int week) async {
    final token = await _tokenDelegate.getToken();
    return _fetchRawWeekJsonWithToken(week, token);
  }

  Future<Map<String, dynamic>> _fetchRawWeekJsonWithToken(
    int week,
    String token,
  ) async {
    try {
      final response = await _dio.post<dynamic>(
        '$_apiUrl?week=$week&kbjcmsid=',
        options: Options(
          headers: {
            'token': token,
            'User-Agent': _userAgent,
            'Referer': 'https://ydjwxt.hunau.edu.cn/hnnydx/',
            'Accept': 'application/json, text/plain, */*',
            'Origin': 'https://ydjwxt.hunau.edu.cn',
            'Content-Type': 'application/json',
          },
        ),
      );

      if (response.statusCode == 200 && response.data != null) {
        final rawData = response.data;
        if (rawData is Map<String, dynamic>) {
          return rawData;
        }
        if (rawData is Map) {
          return rawData.cast<String, dynamic>();
        }
        throw const UpstreamChangedException(
          'Unexpected timetable response payload type',
        );
      }

      throw NetworkFailureException(
        'HTTP ${response.statusCode} while fetching week $week',
      );
    } on DioException catch (e, st) {
      throw NetworkFailureException(
        'Failed to fetch week $week timetable: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }

  @override
  Future<TimetableFetchResult> fetchSemesterTimetable({
    int maxWeeks = 20,
    DateTime? firstWeekMonday,
    void Function(String progress)? onProgress,
  }) async {
    onProgress?.call('正在进行身份验证...');
    final token = await _tokenDelegate.getToken();

    DateTime? calculatedFirstWeekMonday = firstWeekMonday;
    if (calculatedFirstWeekMonday == null) {
      onProgress?.call('正在校准学期时间...');
      final week1Json = await _fetchRawWeekJsonWithToken(1, token);
      calculatedFirstWeekMonday = YdjwxtJsonParser.extractFirstWeekMonday(
        week1Json,
        onError: (e) =>
            _log(CampusLogLevel.warning, 'extractFirstWeekMonday failed: $e'),
      );
    }

    onProgress?.call('正在同步全学期课表...');
    final results = await Future.wait([
      for (int week = 1; week <= maxWeeks; week++)
        _fetchRawWeekJsonWithToken(week, token),
    ]);

    final allWeeksData = <List<CourseModel>>[];
    for (final rawJson in results) {
      allWeeksData.add(
        YdjwxtJsonParser.parseWeekJson(
          rawJson,
          onError: (e) =>
              _log(CampusLogLevel.warning, 'parseWeekJson failed: $e'),
        ),
      );
    }

    onProgress?.call('正在整理课程数据...');
    final mergedCourses = YdjwxtJsonParser.mergeWeeks(allWeeksData);
    if (mergedCourses.isEmpty) {
      throw const CampusException('未能获取到有效的课程数据，请确认本学期是否有课。');
    }

    return TimetableFetchResult(
      courses: mergedCourses,
      firstWeekMonday: calculatedFirstWeekMonday,
      weeksFetched: maxWeeks,
    );
  }
}
