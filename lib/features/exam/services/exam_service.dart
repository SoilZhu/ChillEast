import 'package:chilleast_core/chilleast_core.dart';

export 'package:chilleast_core/chilleast_core.dart' show ExamDetailInfo;

/// 考试日程服务（委托给 `chilleast_core` 的 [ExamGateway] 与 [ExamParser]）。
class ExamService {
  final ExamGateway? _gatewayCache;

  ExamService({ExamGateway? gateway}) : _gatewayCache = gateway;

  static const String examListUrl = ExamGatewayImpl.examListUrl;
  static const String mobileUA = ExamGatewayImpl.mobileUA;
  static const String browserUA = mobileUA;
  static const Map<String, String> examListHeaders =
      ExamGatewayImpl.examListHeaders;
  static const Map<String, String> examDetailHeaders =
      ExamGatewayImpl.examDetailHeaders;

  ExamGateway get _gateway =>
      _gatewayCache ??
      (throw StateError('ExamService requires an injected ExamGateway'));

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
    String taskUrl,
  ) async {
    final gw = _gateway;
    if (gw is ExamGatewayImpl) {
      return gw.fetchExamDetailContent(taskUrl);
    }
    return null;
  }

  Future<List<ExamScheduleModel>> fetchExams({
    List<ExamScheduleModel>? cachedExams,
  }) =>
      _gateway.fetchExams();

  /// 兼容接口：委托给 fetchExams
  Future<List<ExamScheduleModel>> fetchUpcomingExams({
    List<ExamScheduleModel>? cachedExams,
    Set<String>? cachedExpiredIds,
    DateTime? referenceTime,
  }) =>
      fetchExams(cachedExams: cachedExams);
}
