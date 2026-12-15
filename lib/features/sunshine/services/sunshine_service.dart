import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/adapters/host_ports_adapters.dart';

final sunshineServiceProvider = Provider((ref) => SunshineService(
      gateway: ref.watch(campusApiProvider).sunshine,
    ));

class SunshineException implements Exception {
  final String message;
  const SunshineException(this.message);
  @override
  String toString() => message;
}

/// 阳光服务（委托给 `chilleast_core` 的 [SunshineGateway]）。
class SunshineService {
  static const String baseUrl = SunshineGatewayImpl.defaultBaseUrl;
  static const String authorizationUrl =
      SunshineGatewayImpl.defaultAuthorizationUrl;

  final SunshineGateway? _gatewayCache;

  SunshineService({SunshineGateway? gateway}) : _gatewayCache = gateway;

  SunshineGateway get _gateway =>
      _gatewayCache ??
      (throw StateError(
        'SunshineService requires an injected SunshineGateway',
      ));

  static String encodeGbkForm(Map<String, String> fields) =>
      SunshineParser.encodeGbkForm(fields);

  Future<T> _wrap<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on CampusException catch (e) {
      throw SunshineException(e.message);
    }
  }

  Future<SunshineStatistics> fetchStatistics() =>
      _wrap(() => _gateway.fetchStatistics());

  Future<List<SunshineLetter>> fetchLetters() =>
      _wrap(() => _gateway.fetchLetters());

  Future<SunshineLetterPage> fetchCompletedLetters({
    int pageIndex = 1,
    int pageSize = 20,
  }) =>
      _wrap(() => _gateway.fetchCompletedLetters(
            pageIndex: pageIndex,
            pageSize: pageSize,
          ));

  Future<List<SunshineTicketDetail>> fetchMyTickets() =>
      _wrap(() => _gateway.fetchMyTickets());

  Future<SunshineTicketDetail> fetchTicketDetail(String id) =>
      _wrap(() => _gateway.fetchTicketDetail(id));

  Future<SunshineFormData> fetchForm() => _wrap(() => _gateway.fetchForm());

  Future<String> submit({
    required SunshineIdentity identity,
    required SunshineDepartment department,
    required String type,
    required String title,
    required String content,
    required String phone,
    required String email,
    required String finishTime,
  }) =>
      _wrap(() => _gateway.submit(
            identity: identity,
            department: department,
            type: type,
            title: title,
            content: content,
            phone: phone,
            email: email,
            finishTime: finishTime,
          ));
}
