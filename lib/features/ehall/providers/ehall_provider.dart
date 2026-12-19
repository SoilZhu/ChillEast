import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/adapters/host_ports_adapters.dart';

final ehallGatewayProvider = Provider<EhallGateway>((ref) {
  return ref.watch(campusApiProvider).ehall;
});

class EhallHomeData {
  const EhallHomeData({
    required this.hotServices,
    required this.allServices,
    required this.classifies,
    required this.departments,
    required this.indexCount,
  });

  final List<EhallServiceItem> hotServices;
  final List<EhallServiceItem> allServices;
  final List<EhallClassify> classifies;
  final List<EhallDepartment> departments;
  final EhallIndexCount indexCount;
}

final ehallHomeDataProvider = FutureProvider.autoDispose<EhallHomeData>((ref) async {
  final gw = ref.watch(ehallGatewayProvider);
  await gw.ensureSession();

  final results = await Future.wait<dynamic>([
    gw.fetchHotServices(),
    gw.fetchClassifies(),
    gw.fetchDepartments(),
    gw.fetchIndexCount().catchError((_) => const EhallIndexCount()),
  ]);

  final hotRaw = results[0] as List<EhallServiceItem>;
  final classifies = results[1] as List<EhallClassify>;
  final departments = results[2] as List<EhallDepartment>;
  final indexCount = results[3] as EhallIndexCount;

  // Fetch services sequentially per category (only 7 small calls) to avoid
  // flooding Waydroid's network/logging pipeline.
  final byId = <String, EhallServiceItem>{};
  for (final c in classifies) {
    final list = await gw.fetchServices(classifyId: c.id);
    for (final item in list) {
      if (item.id.isNotEmpty) byId[item.id] = item;
    }
  }
  final allRaw = byId.values.toList(growable: false);

  // Deduplicate IDs across hot + all and filter out services without permission.
  final allIds = <String>{
    for (final s in allRaw)
      if (s.id.isNotEmpty) s.id,
    for (final s in hotRaw)
      if (s.id.isNotEmpty) s.id,
  };
  final permittedIds = <String>{};
  var permissionCheckAvailable = true;
  for (final id in allIds) {
    if (!permissionCheckAvailable) {
      permittedIds.add(id);
      continue;
    }
    try {
      final allowed = await gw.hasPermission(id);
      if (allowed) permittedIds.add(id);
    } catch (_) {
      // Stop spamming if session/endpoint rejects havePower; keep remaining visible.
      permissionCheckAvailable = false;
      permittedIds.add(id);
    }
  }

  final allServices = allRaw
      .where((s) => permittedIds.contains(s.id))
      .toList(growable: false);
  final hotServices = hotRaw
      .where((s) => permittedIds.contains(s.id))
      .toList(growable: false);

  return EhallHomeData(
    hotServices: hotServices,
    classifies: classifies,
    departments: departments,
    allServices: allServices,
    indexCount: indexCount,
  );
});

final ehallServiceDetailProvider =
    FutureProvider.autoDispose.family<EhallServiceDetail, String>((ref, id) {
  return ref.watch(ehallGatewayProvider).fetchServiceDetail(id);
});

final ehallOrdersProvider = FutureProvider.autoDispose
    .family<EhallPage<EhallOrderItem>, EhallOrderStatus>((ref, status) {
  return ref.watch(ehallGatewayProvider).fetchOrders(
        status: status,
        pageSize: 30,
      );
});

typedef EhallOrderDetailKey = ({
  String orderId,
  String orderType,
  String processInstanceId,
});

final ehallOrderDetailProvider = FutureProvider.autoDispose
    .family<EhallOrderDetail, EhallOrderDetailKey>((ref, key) {
  return ref.watch(ehallGatewayProvider).fetchOrderDetail(
        orderId: key.orderId,
        orderType: key.orderType,
        processInstanceId: key.processInstanceId,
      );
});
