import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';

import '../../../core/adapters/host_ports_adapters.dart';
import '../../../core/network/dio_client.dart';

export 'package:chilleast_core/chilleast_core.dart' show ExamDetailInfo;

/// 考试日程服务（委托给 `chilleast_core` 的 [ExamGatewayImpl] 与 [ExamParser]）。
class ExamService {
  final Dio? _dioOverride;
  final DioClient? _dioClient;
  ExamGateway? _gatewayCache;

  ExamService({dynamic dioClient, ExamGateway? gateway})
      : _dioOverride = dioClient is Dio ? dioClient : null,
        _dioClient = (gateway != null || dioClient is Dio)
            ? null
            : (dioClient as DioClient? ?? DioClient()),
        _gatewayCache = gateway;

  static const String examListUrl = ExamGatewayImpl.examListUrl;
  static const String mobileUA = ExamGatewayImpl.mobileUA;
  static const String browserUA = mobileUA;
  static const Map<String, String> examListHeaders =
      ExamGatewayImpl.examListHeaders;
  static const Map<String, String> examDetailHeaders =
      ExamGatewayImpl.examDetailHeaders;

  ExamGateway get _gateway => _gatewayCache ??= ExamGatewayImpl(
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

  static void excludeDynamicNowTime(dynamic document) =>
      ExamParser.excludeDynamicNowTime(document);

  static DateTime? parseDateTimeString(String str) =>
      ExamParser.parseDateTimeString(str);

  /// 抓取考试详情页（委托给 [ExamGatewayImpl.fetchExamDetailContent]）。
  Future<({String html, String finalUrl})?> fetchExamDetailContent(
    String taskUrl, {
    Dio? dioClient,
  }) async {
    final gw = dioClient != null
        ? ExamGatewayImpl(dio: dioClient, logger: appCampusLogger)
        : _gateway;
    if (gw is ExamGatewayImpl) {
      return gw.fetchExamDetailContent(taskUrl);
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
