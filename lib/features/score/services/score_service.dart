import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/adapters/host_ports_adapters.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/services/ydjwxt_auth_service.dart';

final scoreServiceProvider = Provider<ScoreService>((ref) => ScoreService(
      dioClient: ref.watch(dioClientProvider),
      authService: ref.watch(ydjwxtAuthServiceProvider),
    ));

/// 成绩查询服务（委托给 `chilleast_core` 的 [ScoreGatewayImpl]）。
class ScoreService {
  final DioClient _dioClient;
  final YdjwxtAuthService _authService;
  ScoreGatewayImpl? _gatewayCache;

  ScoreService({
    DioClient? dioClient,
    YdjwxtAuthService? authService,
  })  : _dioClient = dioClient ?? DioClient(),
        _authService = authService ?? YdjwxtAuthService();

  ScoreGatewayImpl get _gateway => _gatewayCache ??= ScoreGatewayImpl(
        dio: _dioClient.dio,
        tokenDelegate: _authService,
        logger: appCampusLogger,
      );

  /// 获取学期列表
  Future<List<SemesterModel>> fetchSemesterList({bool isRetry = false}) async {
    if (isRetry) {
      await _authService.getToken(forceRefresh: true);
    }
    return _gateway.fetchSemesterList();
  }

  /// 获取指定学期的成绩列表
  Future<List<ScoreModel>> fetchScores({
    required String semester,
    bool isRetry = false,
  }) async {
    if (isRetry) {
      await _authService.getToken(forceRefresh: true);
    }
    return _gateway.fetchScores(semester: semester);
  }
}
