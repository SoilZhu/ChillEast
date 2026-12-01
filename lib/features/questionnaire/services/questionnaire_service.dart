import 'package:chilleast_core/chilleast_core.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/state/session_lifecycle_registry.dart';

/// Overridable hook for XGXT CAS re-login, wired at app startup so
/// `features/questionnaire` never imports `features/xgxt`.
final questionnaireXgxtReloginProvider =
    Provider<Future<void> Function()?>((ref) => null);

final questionnaireServiceProvider = Provider((ref) => QuestionnaireService(
      dioClient: ref.watch(dioClientProvider),
      reauthenticate: ref.read(sessionAuthGatewayProvider).silentLogin,
      xgxtRelogin: ref.watch(questionnaireXgxtReloginProvider),
    ));

class QuestionnaireException implements Exception {
  final String message;
  const QuestionnaireException(this.message);
  @override
  String toString() => message;
}

/// 学工问卷服务（委托给 `chilleast_core` 的 [QuestionnaireGatewayImpl]）。
class QuestionnaireService {
  final Dio? _client;
  final DioClient? _dioClient;
  final Future<void> Function()? _reauthenticate;
  final Future<void> Function()? _xgxtRelogin;
  QuestionnaireGatewayImpl? _gatewayCache;

  QuestionnaireService({
    Dio? dio,
    DioClient? dioClient,
    Future<void> Function()? reauthenticate,
    Future<void> Function()? xgxtRelogin,
  })  : _client = dio,
        _dioClient = dio != null ? null : (dioClient ?? DioClient()),
        _reauthenticate = reauthenticate,
        _xgxtRelogin = xgxtRelogin;

  QuestionnaireGatewayImpl get _gateway =>
      _gatewayCache ??= QuestionnaireGatewayImpl(
        dio: _client ?? _dioClient!.dio,
        reauthenticate: _reauthenticate,
        xgxtRelogin: _xgxtRelogin,
      );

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
