import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/adapters/host_ports_adapters.dart';

final dormitoryServiceProvider = Provider<DormitoryService>((ref) {
  return DormitoryService(
    gateway: ref.watch(campusApiProvider).dormitory,
  );
});

/// 宿舍信息服务（委托给 `chilleast_core` 的 [DormitoryGateway]）。
class DormitoryService {
  DormitoryService({DormitoryGateway? gateway}) : _gateway = gateway;

  final DormitoryGateway? _gateway;

  DormitoryGateway get _resolvedGateway =>
      _gateway ??
      (throw StateError(
        'DormitoryService requires an injected DormitoryGateway',
      ));

  Future<DormitoryInfo?> getCachedDormitoryInfo() =>
      _resolvedGateway.getCachedDormitoryInfo();

  Future<void> saveCachedDormitoryInfo(DormitoryInfo info) =>
      _resolvedGateway.saveCachedDormitoryInfo(info);

  Future<void> clearCache() => _resolvedGateway.clearCache();

  Future<DormitoryInfo> fetchDormitoryInfo({bool forceRefresh = false}) =>
      _resolvedGateway.fetchDormitoryInfo(forceRefresh: forceRefresh);
}
