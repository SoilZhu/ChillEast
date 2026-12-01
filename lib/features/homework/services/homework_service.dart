import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/adapters/host_ports_adapters.dart';
import '../../../core/network/dio_client.dart';

final homeworkServiceProvider = Provider<HomeworkService>((ref) {
  return HomeworkService(dioClient: ref.watch(dioClientProvider));
});

/// 作业查询服务（委托给 `chilleast_core` 的 [HomeworkGatewayImpl]）。
class HomeworkService {
  HomeworkService({DioClient? dioClient})
      : _dioClient = dioClient ?? DioClient();

  final DioClient _dioClient;
  HomeworkGatewayImpl? _gatewayCache;

  HomeworkGatewayImpl get _gateway => _gatewayCache ??= HomeworkGatewayImpl(
        dio: _dioClient.dio,
        logger: appCampusLogger,
      );

  /// 抓取并同步最新的作业
  Future<List<HomeworkModel>> fetchHomeworkList(String studentId) =>
      _gateway.fetchHomeworkList(studentId: studentId);
}
