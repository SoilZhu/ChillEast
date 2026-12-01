import '../models/questionnaire_models.dart';

/// Pure-Dart gateway interface for XGXT questionnaires (`xgxt.hunau.edu.cn`).
abstract interface class QuestionnaireGateway {
  /// Fetches the list of questionnaires.
  Future<List<QuestionnaireItem>> fetchList();

  /// Fetches full question details for [item].
  Future<QuestionnaireDetail> fetchDetail(QuestionnaireItem item);

  /// Submits answers for [detail]. Does not automatically retry writes.
  Future<void> submit({
    required QuestionnaireDetail detail,
    required Map<String, dynamic> answers,
  });
}
