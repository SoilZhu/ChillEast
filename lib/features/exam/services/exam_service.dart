import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:html/dom.dart' as dom;

import '../../../core/adapters/host_ports_adapters.dart';
import '../../../core/network/dio_client.dart';

export 'package:chilleast_core/chilleast_core.dart' show ExamDetailInfo;

/// 考试日程服务（委托给 `chilleast_core` 的 [ExamGatewayImpl] 与 [ExamParser]）。
class ExamService {
  final Dio? _dioOverride;
  final DioClient? _dioClient;
  ExamGatewayImpl? _gatewayCache;

  ExamService({dynamic dioClient})
      : _dioOverride = dioClient is Dio ? dioClient : null,
        _dioClient = dioClient is Dio
            ? null
            : (dioClient as DioClient? ?? DioClient());

  static const String examListUrl = ExamGatewayImpl.examListUrl;
  static const String mobileUA = ExamGatewayImpl.mobileUA;
  static const String browserUA = mobileUA;
  static const Map<String, String> examListHeaders =
      ExamGatewayImpl.examListHeaders;
  static const Map<String, String> examDetailHeaders =
      ExamGatewayImpl.examDetailHeaders;

  ExamGatewayImpl get _gateway => _gatewayCache ??= ExamGatewayImpl(
        dio: _dioOverride ?? _dioClient!.dio,
        logger: appCampusLogger,
      );

  static String buildTaskExamUrl(String rawData) =>
      ExamParser.buildTaskExamUrl(rawData);

  List<Map<String, String>> parseExamListHtml(String html) =>
      ExamParser.parseExamListHtml(html);

  ExamDetailInfo? parseExamDetailHtml(String html) =>
      ExamParser.parseExamDetailHtml(html);

  static bool isNotStartedOrInProgress(String status) =>
      ExamParser.isPendingOrUnfinished(status);

  static void excludeDynamicNowTime(dom.Document document) =>
      ExamParser.excludeDynamicNowTime(document);

  static DateTime? parseDateTimeString(String str) =>
      ExamParser.parseDateTimeString(str);

  /// 抓取考试详情页（供单元测试和特定调用方直接传入自定义 Dio）。
  Future<({String html, String finalUrl})?> fetchExamDetailContent(
    String taskUrl, {
    Dio? dioClient,
  }) async {
    final client = dioClient ?? _dioOverride ?? _dioClient!.dio;
    try {
      final response = await client.get(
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
                ? '${ExamParser.hostPrefix}$lookUrl'
                : '${ExamParser.hostPrefix}/$lookUrl';
          }
          final lookResp = await client.get(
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
      appCampusLogger(
        CampusLogLevel.warning,
        'Failed to fetch exam detail from $taskUrl: $e',
      );
    }
    return null;
  }

  Future<List<ExamScheduleModel>> fetchExams({
    List<ExamScheduleModel>? cachedExams,
    Dio? dioClient,
  }) {
    if (dioClient != null) {
      return ExamGatewayImpl(dio: dioClient, logger: appCampusLogger)
          .fetchExams();
    }
    return _gateway.fetchExams();
  }

  /// 兼容接口：委托给 fetchExams
  Future<List<ExamScheduleModel>> fetchUpcomingExams({
    List<ExamScheduleModel>? cachedExams,
    Set<String>? cachedExpiredIds,
    DateTime? referenceTime,
  }) =>
      fetchExams(cachedExams: cachedExams);
}
