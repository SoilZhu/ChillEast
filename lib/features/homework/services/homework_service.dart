import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/adapters/host_ports_adapters.dart';
import '../../../core/network/dio_client.dart';

final homeworkServiceProvider = Provider<HomeworkService>((ref) {
  return HomeworkService(gateway: ref.watch(campusApiProvider).homework);
});

/// 作业查询服务（委托给 `chilleast_core` 的 [HomeworkGateway]）。
class HomeworkService {
  HomeworkService({DioClient? dioClient, HomeworkGateway? gateway})
      : _dioClient = dioClient ?? DioClient(),
        _gatewayCache = gateway;

  final DioClient _dioClient;
  HomeworkGateway? _gatewayCache;

  HomeworkGateway get _gateway => _gatewayCache ??= HomeworkGatewayImpl(
        dio: _dioClient.dio,
        logger: appCampusLogger,
      );

  /// 抓取并同步最新的作业
  Future<List<HomeworkModel>> fetchHomeworkList(String studentId) =>
      _gateway.fetchHomeworkList(studentId: studentId);
}
