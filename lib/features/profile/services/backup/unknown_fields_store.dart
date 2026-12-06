import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../../../core/utils/app_logger.dart';
import '../../../../core/utils/atomic_storage_helper.dart';
import 'backup_contributor.dart';

/// Handles extraction, merging, and local passthrough persistence ("暗盒") for
/// forward-compatible unknown backup fields.
class UnknownFieldsStore {
  const UnknownFieldsStore._();

  static const Set<String> knownTopLevelKeys = {
    'format',
    'version',
    'exportedAt',
    'appVersion',
    'settings',
    'localData',
  };

  /// Extracts unknown fields across top-level, `settings`, and `localData`
  /// using the registered [contributors]' schemas.
  static Map<String, dynamic> extract(
    Map<String, dynamic> backup,
    List<BackupContributor> contributors,
  ) {
    final unknown = <String, dynamic>{};

    // 1. 顶级未知键
    for (final entry in backup.entries) {
      if (!knownTopLevelKeys.contains(entry.key)) {
        unknown[entry.key] = entry.value;
      }
    }

    final knownSettingsKeys = {
      for (final c in contributors) ...c.knownSettingsKeys,
    };
    final knownLocalDataKeys = {
      for (final c in contributors) ...c.knownLocalDataKeys,
    };

    // 2. settings 下的未知键与子结构
    final rawSettings = backup['settings'];
    if (rawSettings is Map) {
      final unknownSettings = <String, dynamic>{};
      for (final entry in rawSettings.entries) {
        final key = entry.key.toString();
        if (!knownSettingsKeys.contains(key)) {
          unknownSettings[key] = entry.value;
        }
      }
      for (final c in contributors) {
        c.extractUnknownSettings(rawSettings, unknownSettings);
      }
      if (unknownSettings.isNotEmpty) {
        unknown['settings'] = unknownSettings;
      }
    }

    // 3. localData 下的未知键
    final rawLocal = backup['localData'];
    if (rawLocal is Map) {
      final unknownLocal = <String, dynamic>{};
      for (final entry in rawLocal.entries) {
        final key = entry.key.toString();
        if (!knownLocalDataKeys.contains(key)) {
          unknownLocal[key] = entry.value;
        }
      }
      if (unknownLocal.isNotEmpty) {
        unknown['localData'] = unknownLocal;
      }
    }

    return unknown;
  }

  /// Merges [unknown] fields back into [base] backup data.
  static Map<String, dynamic> merge(
    Map<String, dynamic> base,
    Map<String, dynamic> unknown,
    List<BackupContributor> contributors,
  ) {
    if (unknown.isEmpty) return base;

    final result = Map<String, dynamic>.from(base);

    // 1. 顶级未知键
    for (final entry in unknown.entries) {
      if (entry.key != 'settings' && entry.key != 'localData') {
        result[entry.key] = entry.value;
      }
    }

    final nestedSettingsKeys = {
      for (final c in contributors) ...c.nestedUnknownSettingsKeys,
    };

    // 2. settings 下的未知键
    final unknownSettings = unknown['settings'];
    if (unknownSettings is Map) {
      final baseSettings = result['settings'] is Map
          ? Map<String, dynamic>.from(result['settings'] as Map)
          : <String, dynamic>{};

      for (final entry in unknownSettings.entries) {
        final key = entry.key.toString();
        if (!nestedSettingsKeys.contains(key)) {
          baseSettings[key] = entry.value;
        }
      }

      for (final c in contributors) {
        c.mergeUnknownSettings(baseSettings, unknownSettings);
      }

      result['settings'] = baseSettings;
    }

    // 3. localData 下的未知键
    final unknownLocal = unknown['localData'];
    if (unknownLocal is Map) {
      final baseLocal = result['localData'] is Map
          ? Map<String, dynamic>.from(result['localData'] as Map)
          : <String, dynamic>{};
      for (final entry in unknownLocal.entries) {
        baseLocal[entry.key.toString()] = entry.value;
      }
      result['localData'] = baseLocal;
    }

    return result;
  }

  /// Saves unknown passthrough fields to [fileName], or deletes the file when
  /// [unknownFields] is empty to prevent stale zombie data.
  static Future<void> save(
    String fileName,
    Map<String, dynamic> unknownFields,
  ) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$fileName');
      if (unknownFields.isEmpty) {
        await _deleteWithBackup(file);
        return;
      }
      await AtomicStorageHelper.atomicWriteString(
        file,
        jsonEncode(unknownFields),
      );
    } catch (e) {
      AppLogger.instance
          .w('Failed to save unknown backup passthrough fields: $e');
    }
  }

  /// Loads unknown passthrough fields from [fileName].
  static Future<Map<String, dynamic>?> load(String fileName) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$fileName');
      final decoded = await AtomicStorageHelper.readJsonWithRecovery(
        file,
        logTag: 'BackupExportService',
      );
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
      return null;
    } catch (e) {
      AppLogger.instance
          .w('Failed to load unknown backup passthrough fields: $e');
      return null;
    }
  }

  /// Deletes the unknown passthrough file and its `.bak` sibling.
  static Future<void> clear(String fileName) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}/$fileName');
      await _deleteWithBackup(file);
    } catch (e) {
      AppLogger.instance
          .w('Failed to clear unknown backup passthrough fields: $e');
    }
  }

  static Future<void> _deleteWithBackup(File file) async {
    if (await file.exists()) {
      await file.delete();
    }
    final bakFile = File('${file.path}.bak');
    if (await bakFile.exists()) {
      await bakFile.delete();
    }
  }
}
