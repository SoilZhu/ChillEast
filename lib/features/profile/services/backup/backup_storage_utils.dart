import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/utils/atomic_storage_helper.dart';

/// Shared primitive serialization, SharedPreferences, and document-file helpers
/// used by backup contributors.
class BackupStorageUtils {
  const BackupStorageUtils._();

  static String? asStringOrNull(dynamic value) {
    if (value == null) return null;
    if (value is String) return value;
    return value.toString();
  }

  static dynamic decodeJson(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  static Future<void> writeInt(
    SharedPreferences prefs,
    String key,
    Map<String, dynamic> parent,
    String field,
  ) async {
    if (!parent.containsKey(field)) return;
    final v = parent[field];
    if (v == null) return;
    if (v is int) {
      await prefs.setInt(key, v);
    } else if (v is num) {
      await prefs.setInt(key, v.toInt());
    } else if (v is String) {
      final parsed = int.tryParse(v);
      if (parsed != null) {
        await prefs.setInt(key, parsed);
      }
    }
  }

  static Future<void> writeDouble(
    SharedPreferences prefs,
    String key,
    Map<String, dynamic> parent,
    String field,
  ) async {
    if (!parent.containsKey(field)) return;
    final v = parent[field];
    if (v == null) return;
    if (v is num) {
      await prefs.setDouble(key, v.toDouble());
    } else if (v is String) {
      final parsed = double.tryParse(v);
      if (parsed != null) {
        await prefs.setDouble(key, parsed);
      }
    }
  }

  static Future<void> writeBool(
    SharedPreferences prefs,
    String key,
    Map<String, dynamic> parent,
    String field,
  ) async {
    if (!parent.containsKey(field)) return;
    final v = parent[field];
    if (v is bool) {
      await prefs.setBool(key, v);
    }
  }

  static Future<String?> readDocFileText(String fileName) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$fileName');
      if (await file.exists()) return file.readAsString();
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<dynamic> readDocFileJson(
    String fileName, {
    String logTag = 'BackupExportService',
  }) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$fileName');
      final decoded = await AtomicStorageHelper.readJsonWithRecovery(
        file,
        logTag: logTag,
      );
      if (decoded != null) return decoded;
      // 容错：若非 JSON 格式文本文件则回退原样返回文本
      return await readDocFileText(fileName);
    } catch (_) {
      return null;
    }
  }

  static Future<void> writeDocFile(
    String fileName,
    Map<String, dynamic> parent,
    String field,
  ) async {
    if (!parent.containsKey(field)) return;
    final v = parent[field];
    if (v == null) return;
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$fileName');
    final content = v is String ? v : jsonEncode(v);
    await AtomicStorageHelper.atomicWriteString(file, content);
  }

  /// Reads manual-only entries (`isManual == true`) from a JSON list file in
  /// the application documents directory.
  static Future<List<Map<String, dynamic>>?> readManualRecords(
    String fileName, {
    bool Function(Map<String, dynamic> item)? extraFilter,
  }) async {
    final raw = await readDocFileJson(fileName);
    if (raw is! List) return null;
    return raw
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .where((item) =>
            item['isManual'] == true &&
            (extraFilter == null || extraFilter(item)))
        .toList();
  }

  /// Merges cloud manual records into a JSON list file while preserving local
  /// scraped items (`isManual != true`) and local-only manual items.
  static Future<void> mergeManualRecords({
    required String fileName,
    required dynamic cloudRecords,
    bool Function(Map<String, dynamic> item)? manualFilter,
    bool Function(Map<String, dynamic> item)? finalFilter,
  }) async {
    if (cloudRecords == null || cloudRecords is! List) return;

    final cloudManual = cloudRecords
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .where((item) =>
            item['isManual'] == true &&
            (manualFilter == null || manualFilter(item)))
        .toList();

    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$fileName');

    var localList = <Map<String, dynamic>>[];
    if (await file.exists()) {
      try {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is List) {
          localList = decoded
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList();
        }
      } catch (_) {}
    }

    final localScraped =
        localList.where((item) => item['isManual'] != true).toList();
    final localManual =
        localList.where((item) => item['isManual'] == true).toList();

    final mergedManual = <Map<String, dynamic>>[];
    final addedIds = <String>{};

    for (final item in cloudManual) {
      final id = item['id']?.toString();
      if (id != null && !addedIds.contains(id)) {
        mergedManual.add(item);
        addedIds.add(id);
      }
    }

    for (final item in localManual) {
      final id = item['id']?.toString();
      if (id != null && !addedIds.contains(id)) {
        mergedManual.add(item);
        addedIds.add(id);
      }
    }

    final combined = [...mergedManual, ...localScraped];
    final finalList = finalFilter == null
        ? combined
        : combined.where(finalFilter).toList();

    await AtomicStorageHelper.atomicWriteString(file, jsonEncode(finalList));
  }

  /// Extracts unknown keys from a flat nested map under [parent].
  static void extractNestedUnknownKeys({
    required Map<dynamic, dynamic> parent,
    required String key,
    required Set<String> knownKeys,
    required Map<String, dynamic> target,
  }) {
    final raw = parent[key];
    if (raw is! Map) return;
    final unknownSub = <String, dynamic>{};
    for (final entry in raw.entries) {
      final subKey = entry.key.toString();
      if (!knownKeys.contains(subKey)) {
        unknownSub[subKey] = entry.value;
      }
    }
    if (unknownSub.isNotEmpty) {
      target[key] = unknownSub;
    }
  }

  /// Merges unknown keys from [unknownParent[key]] back into [baseParent[key]].
  static void mergeNestedUnknownKeys({
    required Map<String, dynamic> baseParent,
    required Map<dynamic, dynamic> unknownParent,
    required String key,
  }) {
    final unknownSub = unknownParent[key];
    if (unknownSub is! Map) return;
    final baseSub = baseParent[key] is Map
        ? Map<String, dynamic>.from(baseParent[key] as Map)
        : <String, dynamic>{};
    for (final entry in unknownSub.entries) {
      baseSub[entry.key.toString()] = entry.value;
    }
    baseParent[key] = baseSub;
  }
}
