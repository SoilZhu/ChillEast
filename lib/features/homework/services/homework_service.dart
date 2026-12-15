import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/adapters/host_ports_adapters.dart';

final homeworkServiceProvider = Provider<HomeworkService>((ref) {
  return HomeworkService(gateway: ref.watch(campusApiProvider).homework);
});

/// 作业查询服务（委托给 `chilleast_core` 的 [HomeworkGateway]）。
class HomeworkService {
  HomeworkService({HomeworkGateway? gateway}) : _gateway = gateway;

  final HomeworkGateway? _gateway;

  HomeworkGateway get _resolvedGateway =>
      _gateway ??
      (throw StateError(
        'HomeworkService requires an injected HomeworkGateway',
      ));

  /// 抓取并同步最新的作业
  Future<List<HomeworkModel>> fetchHomeworkList(String studentId) =>
      _resolvedGateway.fetchHomeworkList(studentId: studentId);
}
