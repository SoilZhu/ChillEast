import 'package:dio/dio.dart';
import '../contracts/academic_gateways.dart';
import '../contracts/campus_exception.dart';
import '../contracts/host_ports.dart';
import '../models/exam_models.dart';
import '../parsers/exam_parser.dart';

/// Pure-Dart implementation of [ExamGateway] talking to Chaoxing exam pages.
class ExamGatewayImpl implements ExamGateway {
  ExamGatewayImpl({
    required Dio dio,
    CampusLogger? logger,
    Duration detailRequestDelay = const Duration(milliseconds: 350),
  })  : _dio = dio,
        _logger = logger,
        _detailRequestDelay = detailRequestDelay;

  static const String examListUrl =
      'https://mooc1-api.chaoxing.com/exam-ans/exam/phone/examcode';
  static const String _hostPrefix = 'https://mooc1-api.chaoxing.com';

  static const String mobileUA =
      'Mozilla/5.0 (Linux; Android 16; MEIZU 20 Build/BQ2A.251110.001-BP2A.250605.031.A3; wv) AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/155.0.8059.43 Mobile Safari/537.36 (schild:94342b5e107aeed65313b309549c3a02) (device:MEIZU 20) Language/zh_CN com.chaoxing.mobile/ChaoXingStudy_3_7.0.4_android_phone_10995_342 (@Kalimdor)_66634f1642df476caf21e176ce4751ba';

  static const Map<String, String> examListHeaders = {
    'Connection': 'keep-alive',
    'Upgrade-Insecure-Requests': '1',
    'User-Agent': mobileUA,
    'Accept':
        'text/html,application/xhtml+xml,application/xml;q=0.9,image/jxl,image/avif,image/webp,image/apng,*/*;q=0.8,application/signed-exchange;v=b3;q=0.7',
    'accept-language': 'zh_CN',
    'X-Requested-With': 'com.chaoxing.mobile',
    'Sec-Fetch-Site': 'none',
    'Sec-Fetch-Mode': 'navigate',
    'Sec-Fetch-User': '?1',
    'Sec-Fetch-Dest': 'document',
    'sec-ch-ua':
        '"Android WebView";v="155", "Chromium";v="155", "Not(A:Brand";v="24"',
    'sec-ch-ua-mobile': '?1',
    'sec-ch-ua-platform': '"Android"',
  };

  static const Map<String, String> examDetailHeaders = {
    'Connection': 'keep-alive',
    'Upgrade-Insecure-Requests': '1',
    'User-Agent': mobileUA,
    'Accept':
        'text/html,application/xhtml+xml,application/xml;q=0.9,image/jxl,image/avif,image/webp,image/apng,*/*;q=0.8,application/signed-exchange;v=b3;q=0.7',
    'accept-language': 'zh_CN',
    'X-Requested-With': 'com.chaoxing.mobile',
    'Referer': examListUrl,
    'Sec-Fetch-Site': 'same-origin',
    'Sec-Fetch-Mode': 'navigate',
    'Sec-Fetch-User': '?1',
    'Sec-Fetch-Dest': 'document',
    'sec-ch-ua':
        '"Android WebView";v="155", "Chromium";v="155", "Not(A:Brand";v="24"',
    'sec-ch-ua-mobile': '?1',
    'sec-ch-ua-platform': '"Android"',
  };

  final Dio _dio;
  final CampusLogger? _logger;
  final Duration _detailRequestDelay;

  void _log(CampusLogLevel level, String message) {
    _logger?.call(level, message);
  }

  @override
  Future<List<Map<String, String>>> fetchExamListItems() async {
    try {
      final response = await _dio.get<dynamic>(
        examListUrl,
        options: Options(
          headers: examListHeaders,
          responseType: ResponseType.plain,
          validateStatus: (status) => status != null && status < 500,
        ),
      );

      final realUriStr = response.realUri.toString();
      if (realUriStr.contains('antispider') || response.statusCode == 202) {
        throw const CampusException('触发了超星安全验证', code: 'antispider');
      }

      if (response.statusCode != 200) {
        throw NetworkFailureException(
          'Failed to fetch exam list: HTTP ${response.statusCode}',
          response.statusCode?.toString(),
        );
      }

      return ExamParser.parseExamListHtml(response.data?.toString() ?? '');
    } on DioException catch (e, st) {
      throw NetworkFailureException(
        'Failed to fetch exam list: ${e.message}',
        e.response?.statusCode?.toString(),
        e,
        st,
      );
    }
  }

  /// Fetches raw HTML and resolved final URL for an exam detail page.
  Future<({String html, String finalUrl})?> fetchExamDetailContent(
    String taskUrl,
  ) async {
    try {
      final response = await _dio.get<dynamic>(
        taskUrl,
        options: Options(
          followRedirects: true,
          maxRedirects: 5,
          validateStatus: (status) => status != null && status < 500,
          headers: examDetailHeaders,
          responseType: ResponseType.plain,
        ),
      );

      if (response.statusCode == 200) {
        return (
          html: response.data.toString(),
          finalUrl: response.realUri.toString(),
        );
      }

      if (response.statusCode != null &&
          response.statusCode! >= 300 &&
          response.statusCode! < 400) {
        final location = response.headers.value('location');
        if (location != null && location.isNotEmpty) {
          var lookUrl = location.trim();
          if (!lookUrl.startsWith('http')) {
            lookUrl = lookUrl.startsWith('/')
                ? '$_hostPrefix$lookUrl'
                : '$_hostPrefix/$lookUrl';
          }
          final lookResp = await _dio.get<dynamic>(
            lookUrl,
            options: Options(
              followRedirects: true,
              headers: examDetailHeaders,
              responseType: ResponseType.plain,
              validateStatus: (status) => status != null && status < 500,
            ),
          );
          if (lookResp.statusCode == 200) {
            return (html: lookResp.data.toString(), finalUrl: lookUrl);
          }
        }
      }
    } catch (e) {
      _log(
        CampusLogLevel.warning,
        'Failed to fetch exam detail from $taskUrl: $e',
      );
    }

    return null;
  }

  @override
  Future<ExamDetailInfo?> fetchExamDetail(String taskUrl) async {
    final content = await fetchExamDetailContent(taskUrl);
    if (content == null) return null;
    return ExamParser.parseExamDetailHtml(content.html);
  }

  @override
  Future<List<ExamScheduleModel>> fetchExams({DateTime? now}) async {
    final items = await fetchExamListItems();
    final targetItems = items
        .where((item) => ExamParser.isPendingOrUnfinished(item['status'] ?? ''))
        .toList();

    final examResults = <ExamScheduleModel>[];
    var fetchedDetailCount = 0;

    for (final item in targetItems) {
      final id = item['id'] ?? '';
      final title = item['title'] ?? '';
      final taskUrl = item['dataUrl'] ?? '';
      final status = item['status'] ?? '';

      if (fetchedDetailCount > 0 && _detailRequestDelay > Duration.zero) {
        await Future<void>.delayed(_detailRequestDelay);
      }
      fetchedDetailCount++;

      try {
        final contentResult = await fetchExamDetailContent(taskUrl);
        if (contentResult != null) {
          final detailInfo = ExamParser.parseExamDetailHtml(contentResult.html);
          if (detailInfo != null) {
            examResults.add(ExamScheduleModel(
              id: id,
              title: title,
              time: detailInfo.startTime,
              endTime: detailInfo.endTime,
              allTimes: detailInfo.allTimes,
              rawTimeStrs: detailInfo.rawTimeStrs,
              detailUrl: contentResult.finalUrl,
              status: status,
              studentName: detailInfo.studentName,
              studentId: detailInfo.studentId,
              createdAt: now ?? DateTime.now(),
            ));
            continue;
          }
        }
      } catch (e) {
        _log(
          CampusLogLevel.warning,
          'Failed to resolve exam detail for $title ($id): $e',
        );
      }

      examResults.add(ExamScheduleModel(
        id: id,
        title: title,
        time: null,
        detailUrl: taskUrl,
        status: status,
        createdAt: now ?? DateTime.now(),
      ));
    }

    final validResults = ExamParser.filterUpcomingAndToday(examResults, now);
    validResults.sort(ExamScheduleModel.compareTime);
    return validResults;
  }
}
