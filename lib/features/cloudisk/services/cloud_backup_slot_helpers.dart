import 'package:chilleast_core/chilleast_core.dart' as core;

/// Pure filename, slot-selection, stale-entry pruning, and legacy-merge
/// helpers for [CloudBackupManager].
abstract final class CloudBackupSlotHelpers {
  static const String filePrefix = 'chilleast-backup-';
  static const String modernFilePrefix = 'chilleast-modern-';
  static const String fixedSlot = 'b';
  static const int defaultKeepCount = 3;

  static String _formatStamp(DateTime? time) {
    final t = time ?? DateTime.now();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}${two(t.month)}${two(t.day)}-'
        '${two(t.hour)}${two(t.minute)}${two(t.second)}';
  }

  /// 现代轨文件名（严格去除无意义槽位字母 b，直接携带时间戳）。
  static String buildModernFileName([DateTime? time]) =>
      '$modernFilePrefix${_formatStamp(time)}.json';

  /// 解析现代轨备份文件名 → (stamp)，不匹配返回 null。
  static ({String stamp})? parseModernFileName(String name) {
    final m = RegExp(
      '^${RegExp.escape(modernFilePrefix)}(\\d{8}-\\d{6})\\.json\$',
    ).firstMatch(name);
    if (m == null) return null;
    return (stamp: m.group(1)!);
  }

  /// 兼容轨文件名：维持老版 main 规范（slot 为 a/b，新备份固定使用 'b'）。
  static String buildFileName([String slot = fixedSlot, DateTime? time]) =>
      '$filePrefix$slot-${_formatStamp(time)}.json';

  /// 解析兼容轨备份文件名 → (slot, stamp)，不匹配返回 null。
  static ({String slot, String stamp})? parseFileName(String name) {
    final m = RegExp(
      '^${RegExp.escape(filePrefix)}([ab])-(\\d{8}-\\d{6})\\.json\$',
    ).firstMatch(name);
    if (m == null) return null;
    return (slot: m.group(1)!, stamp: m.group(2)!);
  }

  /// 目标槽位：固定为 b，兼容历史调用。
  static String pickTargetSlot([String? activeSlot]) => fixedSlot;

  /// 从目录条目中挑出最新的现代备份文件（按 stamp 字典序即时间序）。
  static Map<String, String>? pickLatestModernBackupEntry(
    List<Map<String, dynamic>> entries,
  ) =>
      _pickLatest(entries, (name) {
        final parsed = parseModernFileName(name);
        return parsed == null ? null : (stamp: parsed.stamp, slot: null);
      });

  /// 从目录条目中挑出最新的兼容备份文件（按 stamp 字典序即时间序）。
  static Map<String, String>? pickLatestBackupEntry(
    List<Map<String, dynamic>> entries,
  ) =>
      _pickLatest(entries, (name) {
        final parsed = parseFileName(name);
        return parsed == null
            ? null
            : (stamp: parsed.stamp, slot: parsed.slot);
      });

  static Map<String, String>? _pickLatest(
    List<Map<String, dynamic>> entries,
    ({String stamp, String? slot})? Function(String name) parse,
  ) {
    Map<String, String>? best;
    for (final e in entries) {
      final name = e['name']?.toString() ?? '';
      final parsed = parse(name);
      if (parsed == null) continue;
      final resid = e['id']?.toString() ?? '';
      final encryptedId = e['encryptedId']?.toString() ?? '';
      if (resid.isEmpty || encryptedId.isEmpty) continue;
      if (best == null || parsed.stamp.compareTo(best['stamp']!) > 0) {
        best = {
          'resid': resid,
          'encryptedId': encryptedId,
          'puid': e['puid']?.toString() ?? '',
          'name': name,
          if (parsed.slot != null) 'slot': parsed.slot!,
          'stamp': parsed.stamp,
        };
      }
    }
    return best;
  }

  /// 从目录条目中挑出需删除的现代备份 resid（严格保留包含本次 [keepResid] 在内的最新 [keepCount] 份）。
  static List<Map<String, String>> pickStaleModernEntries(
    List<Map<String, dynamic>> entries,
    String keepResid, {
    int keepCount = defaultKeepCount,
  }) =>
      _pickStale(
        entries,
        keepResid,
        keepCount: keepCount,
        parseStamp: (name) => parseModernFileName(name)?.stamp,
      );

  /// 从目录条目中挑出需删除的兼容备份 resid（严格保留包含本次 [keepResid] 在内的最新 [keepCount] 份）。
  static List<Map<String, String>> pickStaleEntries(
    List<Map<String, dynamic>> entries,
    String keepResid, {
    int keepCount = defaultKeepCount,
  }) =>
      _pickStale(
        entries,
        keepResid,
        keepCount: keepCount,
        parseStamp: (name) => parseFileName(name)?.stamp,
      );

  static List<Map<String, String>> _pickStale(
    List<Map<String, dynamic>> entries,
    String keepResid, {
    required int keepCount,
    required String? Function(String name) parseStamp,
  }) {
    final valid =
        <({String resid, String encryptedId, String puid, String stamp})>[];
    for (final e in entries) {
      final stamp = parseStamp(e['name']?.toString() ?? '');
      if (stamp == null) continue;
      final resid = e['id']?.toString() ?? '';
      final encryptedId = e['encryptedId']?.toString() ?? '';
      if (resid.isEmpty || encryptedId.isEmpty) continue;
      valid.add((
        resid: resid,
        encryptedId: encryptedId,
        puid: e['puid']?.toString() ?? '',
        stamp: stamp,
      ));
    }

    valid.sort((a, b) => b.stamp.compareTo(a.stamp));

    final keptResids = <String>{};
    if (keepResid.isNotEmpty && valid.any((v) => v.resid == keepResid)) {
      keptResids.add(keepResid);
    }
    for (final item in valid) {
      if (keptResids.length >= keepCount) break;
      keptResids.add(item.resid);
    }

    return [
      for (final item in valid)
        if (!keptResids.contains(item.resid) && item.resid != keepResid)
          {
            'resid': item.resid,
            'encryptedId': item.encryptedId,
            'puid': item.puid,
          },
    ];
  }

  /// 当老版设备产生较新的兼容快照时，将现代全量数据与老版的较新通用修改进行智能合并。
  static Map<String, dynamic> mergeModernWithLegacy(
    Map<String, dynamic> modern,
    Map<String, dynamic> legacy, {
    String modernFormat = 'chilleast-modern',
  }) {
    final merged = core.CloudiskBackupRules.merge(modern, legacy);
    merged['format'] = modernFormat;
    return merged;
  }
}
