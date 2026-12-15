import 'package:chilleast_core/chilleast_core.dart';

/// 报修表单中“报修区域 → 所在楼栋”的兼容处理。
///
/// 报修平台把楼栋字段声明为普通 reference/lookup，但楼栋实际还受“报修区域”
/// 过滤；旧客户端只请求字段自身的 referenceType，导致宿舍区域仍返回教学楼。
class RepairAreaQuery {
  RepairAreaQuery._();

  static const String areaLabel = '报修区域';

  static bool isAreaField(RepairField field) =>
      !field.hidden && field.label.contains(areaLabel);

  static bool isBuildingField(RepairField field) =>
      !field.hidden &&
      (field.label.contains('楼栋') || field.label.contains('所在楼宇'));

  /// 构造 `/v2/cmdb/ci/page` / `ci/list` 的查询参数。
  static Map<String, dynamic> referenceParams({
    String query = '',
    String? areaCode,
  }) {
    final conditions = <Map<String, dynamic>>[];
    if (areaCode != null && areaCode.trim().isNotEmpty) {
      conditions.add(
        _condition('quyu', 'eq', areaCode.trim()),
      );
    }
    return {
      'pageSize': 100,
      'pageIndex': 1,
      'orders': [
        {'name': 'display_name', 'type': 'asc'},
      ],
      'filter': {
        if (conditions.isNotEmpty) 'attribute': {'and': conditions},
        'query': query,
      },
    };
  }

  /// 构造 `/v2/cmdb/meta/lookup/page` 的查询参数。
  static Map<String, dynamic> lookupParams({
    required String lookupType,
    List<String>? notInNames,
    String? areaCode,
  }) {
    final conditions = <Map<String, dynamic>>[
      _condition('lookup_type', 'eq', lookupType),
      if (notInNames != null && notInNames.isNotEmpty)
        _condition('name', 'notin', notInNames),
      if (areaCode != null && areaCode.trim().isNotEmpty)
        _condition('quyu', 'eq', areaCode.trim()),
    ];
    return {
      'orders': [
        {'name': 'index', 'type': 'asc'},
      ],
      'filter': {
        'attribute': {'and': conditions},
        'query': '',
      },
      'pageSize': 100,
      'pageIndex': 1,
    };
  }

  /// 解析 reference 结果，并尽量在客户端再校验一次区域。
  static List<RepairChoice> parseReferenceChoices(
    dynamic result, {
    String? areaCode,
    String? areaLabel,
  }) {
    final choices = <RepairChoice>[];
    for (final row in _rows(result)) {
      if (!_matchesArea(row, areaCode, areaLabel)) continue;
      final id = '${row['id'] ?? ''}';
      final label = '${row['display_name'] ?? row['name'] ?? ''}';
      if (id.isNotEmpty && label.isNotEmpty) {
        choices.add(RepairChoice(id, label));
      }
    }
    return choices.take(100).toList();
  }

  /// 解析 lookup 结果；lookup 的值通常保存在 name 字段。
  static List<RepairChoice> parseLookupChoices(
    dynamic result, {
    String? areaCode,
    String? areaLabel,
  }) {
    final choices = <RepairChoice>[];
    for (final row in _rows(result)) {
      if (!_matchesArea(row, areaCode, areaLabel)) continue;
      final id = '${row['name'] ?? row['id'] ?? ''}';
      final label = '${row['display_name'] ?? row['name'] ?? ''}';
      if (id.isNotEmpty && label.isNotEmpty) {
        choices.add(RepairChoice(id, label));
      }
    }
    return choices.take(100).toList();
  }

  static Map<String, dynamic> _condition(
    String name,
    String operator,
    Object value,
  ) {
    return {
      'simple': {
        'name': name,
        'operator': operator,
        'value': value,
      },
    };
  }

  static List<Map<String, dynamic>> _rows(dynamic result) {
    dynamic list;
    if (result is Map && result['data'] is List) {
      list = result['data'];
    } else if (result is List) {
      list = result;
    }
    if (list is! List) return const [];
    return list
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList(growable: false);
  }

  static bool _matchesArea(
    Map<String, dynamic> row,
    String? areaCode,
    String? areaLabel,
  ) {
    if (areaCode == null || areaCode.trim().isEmpty) return true;
    final candidates = _areaCandidates(areaCode, areaLabel);

    // 平台通常直接返回区域代码 quyu。
    final direct = row['quyu'];
    if (direct != null && direct.toString().trim().isNotEmpty) {
      return candidates.contains(direct.toString().trim());
    }

    final relationKeys = [
      'parentAttribute',
      'building',
      'area',
      'region',
      'campus',
      'qy',
      'ssqy',
      'parentId',
      'parent',
    ];
    final relations = <String>[];
    for (final key in relationKeys) {
      final value = row[key];
      if (value is Map) {
        for (final idKey in ['id', 'name']) {
          final id = value[idKey]?.toString().trim() ?? '';
          if (id.isNotEmpty) relations.add(id);
        }
      } else if (value != null && value.toString().trim().isNotEmpty) {
        relations.add(value.toString().trim());
      }
    }
    if (relations.isNotEmpty) {
      return relations.any(candidates.contains);
    }

    final path = [
      row['name_path'],
      row['display_name'],
      row['name'],
    ].where((e) => e != null).map((e) => e.toString()).join(' ');
    return _areaCandidates(areaCode, areaLabel, includeCode: false)
        .any((candidate) => candidate.isNotEmpty && path.contains(candidate));
  }

  static Set<String> _areaCandidates(
    String? areaCode,
    String? areaLabel, {
    bool includeCode = true,
  }) {
    final result = <String>{};
    if (includeCode && areaCode != null && areaCode.trim().isNotEmpty) {
      result.add(areaCode.trim());
    }
    if (areaLabel != null && areaLabel.trim().isNotEmpty) {
      final label = areaLabel.trim();
      result.add(label);
      for (final part in label.split(RegExp(r'[-—–]'))) {
        if (part.trim().isNotEmpty) result.add(part.trim());
      }
      result.add(label.replaceFirst(RegExp(r'(校区|片区|区域|区)$'), ''));
    }
    result.remove('');
    return result;
  }
}
