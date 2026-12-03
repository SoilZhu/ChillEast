import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/adapters/host_ports_adapters.dart';
import '../../../core/network/dio_client.dart';

final classroomServiceProvider = Provider<ClassroomService>((ref) {
  return ClassroomService(gateway: ref.watch(campusApiProvider).classrooms);
});

/// 空教室查询服务（委托给 `chilleast_core` 的 [ClassroomGateway]）。
class ClassroomService {
  final DioClient _dioClient;
  ClassroomGateway? _gatewayCache;

  ClassroomService({DioClient? dioClient, ClassroomGateway? gateway})
      : _dioClient = dioClient ?? DioClient(),
        _gatewayCache = gateway;

  ClassroomGateway get _gateway =>
      _gatewayCache ??= ClassroomGatewayImpl(
        dio: _dioClient.dio,
        logger: appCampusLogger,
      );

  /// 获取查询选项 (从 HTML 解析)
  Future<ClassroomInquiryOptions> fetchOptions() => _gateway.fetchOptions();

  /// 查询空教室
  Future<List<ClassroomModel>> queryClassrooms({
    required String building,
    required String week,
    required String jc,
    required String day,
  }) =>
      _gateway.queryClassrooms(
        building: building,
        week: week,
        jc: jc,
        day: day,
      );
}
