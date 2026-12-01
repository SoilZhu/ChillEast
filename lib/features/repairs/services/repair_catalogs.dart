import '../models/repair_models.dart';

/// Static catalog metadata and resolution helpers for the repair platform.
class RepairCatalogs {
  static const catalogs = <RepairCatalog>[
    RepairCatalog(
      id: '5bbbaf0a-b7b7-11eb-b305-4bcc6b2984af',
      title: '后勤报修',
      subtitle: '宿舍、公共设施与生活服务',
      department: '后勤保障中心',
      processId: '4e2cc26d-08b4-4cab-a3a7-fba23a23e11d',
    ),
    RepairCatalog(
      id: 'b4435ca0-99f6-11ec-bf7a-177427586306',
      title: '校园网络报修',
      subtitle: '无线网络、网线与校园网故障',
      department: '信息与网络中心',
      processId: 'd86a31ef-6e54-4da5-8c8f-a881986ec422',
    ),
    RepairCatalog(
      id: 'f11e3e78-9ace-11ec-9f07-f7b2f4ca88d7',
      title: '一校通报修',
      subtitle: '一卡通、数字校园与信息化设备',
      department: '信息与网络中心',
      processId: 'aa21a42a-a2f7-48a7-aae6-fc374e4ebc44',
    ),
    RepairCatalog(
      id: 'ffa62964-9539-11ec-a409-0f7763ad71f7',
      title: '业务系统报修',
      subtitle: '教务、门户及其他业务系统',
      department: '信息与网络中心',
      processId: 'f83a50f6-95f9-41d9-bf27-851f340035a4',
    ),
  ];

  /// Resolves the matching [RepairCatalog] for an existing [RepairOrder].
  static RepairCatalog resolveCatalog(RepairOrder order) {
    if (order.catalogId.isNotEmpty) {
      final match = catalogs.where((c) => c.id == order.catalogId).firstOrNull;
      if (match != null) return match;
    }

    final processRaw = order.raw['process'];
    final processId = processRaw is Map ? '${processRaw['id'] ?? ''}' : '';
    if (processId.isNotEmpty) {
      final match = catalogs.where((c) => c.processId == processId).firstOrNull;
      if (match != null) return match;
    }

    final byCatalogTitle =
        catalogs.where((c) => c.title == order.catalog).firstOrNull;
    if (byCatalogTitle != null) return byCatalogTitle;

    final allText = [
      order.catalog,
      order.title,
      order.department,
      processRaw is Map ? '${processRaw['display_name'] ?? ''}' : '',
      order.raw['type'] is Map
          ? '${order.raw['type']['name_path'] ?? order.raw['type']['display_name'] ?? ''}'
          : '',
    ].join(' ');

    if (allText.contains('业务') || allText.contains('信息系统')) {
      return catalogs.firstWhere((c) => c.title == '业务系统报修');
    }
    if (allText.contains('一校通') || allText.contains('一卡通')) {
      return catalogs.firstWhere((c) => c.title == '一校通报修');
    }
    if (allText.contains('网络') || allText.contains('校园网')) {
      return catalogs.firstWhere((c) => c.title == '校园网络报修');
    }
    if (allText.contains('后勤')) {
      return catalogs.firstWhere((c) => c.title == '后勤报修');
    }

    return catalogs.first;
  }
}
