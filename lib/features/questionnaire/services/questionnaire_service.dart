import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/adapters/host_ports_adapters.dart';

/// Overridable hook for XGXT CAS re-login, wired at app startup so
/// `features/questionnaire` never imports `features/xgxt`.
final questionnaireXgxtReloginProvider =
    Provider<Future<void> Function()?>((ref) => null);

final questionnaireServiceProvider = Provider((ref) => QuestionnaireService(
      gateway: ref.watch(campusApiProvider).questionnaire,
    ));

class QuestionnaireException implements Exception {
  final String message;
  const QuestionnaireException(this.message);
  @override
  String toString() => message;
}

/// 学工问卷服务（委托给 `chilleast_core` 的 [QuestionnaireGateway]）。
class QuestionnaireService {
  final QuestionnaireGateway? _gatewayCache;

  QuestionnaireService({QuestionnaireGateway? gateway})
      : _gatewayCache = gateway;

  QuestionnaireGateway get _gateway =>
      _gatewayCache ??
      (throw StateError(
        'QuestionnaireService requires an injected QuestionnaireGateway',
      ));

  Future<T> _wrap<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on CampusException catch (e) {
      throw QuestionnaireException(e.message);
    }
  }

  Future<List<QuestionnaireItem>> fetchList() =>
      _wrap(() => _gateway.fetchList());

  Future<QuestionnaireDetail> fetchDetail(QuestionnaireItem item) =>
      _wrap(() => _gateway.fetchDetail(item));

  Future<void> submit({
    required QuestionnaireDetail detail,
    required Map<String, dynamic> answers,
  }) =>
      _wrap(() => _gateway.submit(detail: detail, answers: answers));
}
