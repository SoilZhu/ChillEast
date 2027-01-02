import 'dart:convert';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:logger/logger.dart';

import 'cloud_backup_contracts.dart';
import 'cloud_backup_slot_helpers.dart';
import 'cloudisk_service.dart';

/// Legacy [CloudiskService]-based remote fetch and pruning transport used when
/// [core.CloudiskBackupGateway] is not injected.
class CloudBackupLegacyTransport {
  CloudBackupLegacyTransport({
    required CloudiskService cloudisk,
    required CloudBackupSerializer serializer,
    required Logger logger,
  })  : _cloudisk = cloudisk,
        _serializer = serializer,
        _logger = logger;

  final CloudiskService _cloudisk;
  final CloudBackupSerializer _serializer;
  final Logger _logger;

  Future<
      ({
        Map<String, dynamic> backup,
        String slot,
        String resid,
        String encryptedId,
        String stamp,
      })?> fetchRemoteBackup() async {
    final session = await _cloudisk.ensureSession();
    final scan = await _findLatestBackups(session);
    final modernEntry = scan.modern;
    final legacyEntry = scan.legacy;

    if (modernEntry == null && legacyEntry == null) return null;

    Map<String, dynamic> backup;
    String activeSlot = CloudBackupSlotHelpers.fixedSlot;
    String activeResid = '';
    String activeEncryptedId = '';
    String stamp = '';

    Future<Map<String, dynamic>> downloadJson(Map<String, String> entry) async {
      final bytes = await _cloudisk.downloadBytes(
        resid: entry['resid']!,
        encryptedId: entry['encryptedId']!,
        puid: entry['puid']!.isNotEmpty ? entry['puid']! : session.puid,
        folderId: session.rootDirId,
      );
      return _serializer.parseBackupJson(utf8.decode(bytes));
    }

    if (modernEntry != null &&
        (legacyEntry == null ||
            modernEntry['stamp']!.compareTo(legacyEntry['stamp']!) >= 0)) {
      backup = await downloadJson(modernEntry);
      activeResid = modernEntry['resid']!;
      activeEncryptedId = modernEntry['encryptedId']!;
      stamp = modernEntry['stamp'] ?? '';
      _logger.i('☁️ Modern cloud backup pulled: ${modernEntry['name']}');
    } else if (legacyEntry != null && modernEntry == null) {
      backup = await downloadJson(legacyEntry);
      activeSlot = legacyEntry['slot']!;
      activeResid = legacyEntry['resid']!;
      activeEncryptedId = legacyEntry['encryptedId']!;
      stamp = legacyEntry['stamp'] ?? '';
      _logger.i(
          '☁️ Legacy backup pulled (upgrading to modern): ${legacyEntry['name']}');
    } else {
      final modernJson = await downloadJson(modernEntry!);
      final legacyJson = await downloadJson(legacyEntry!);
      backup = CloudBackupSlotHelpers.mergeModernWithLegacy(
        modernJson,
        legacyJson,
        modernFormat: _serializer.modernBackupFormat,
      );
      activeResid = modernEntry['resid']!;
      activeEncryptedId = modernEntry['encryptedId']!;
      stamp = legacyEntry['stamp'] ?? modernEntry['stamp'] ?? '';
      _logger.i('☁️ Merged modern backup with newer legacy backup');
    }

    return (
      backup: backup,
      slot: activeSlot,
      resid: activeResid,
      encryptedId: activeEncryptedId,
      stamp: stamp,
    );
  }

  Future<({Map<String, String>? modern, Map<String, String>? legacy})>
      _findLatestBackups(CloudiskSession session) async {
    Map<String, String>? bestModern;
    Map<String, String>? bestLegacy;
    var page = 1;
    const size = 60;
    for (var i = 0; i < 5; i++) {
      final result =
          await _cloudisk.listRes(parentId: session.rootDirId, page: page);
      final modernCandidate =
          CloudBackupSlotHelpers.pickLatestModernBackupEntry(result.entries);
      if (modernCandidate != null &&
          (bestModern == null ||
              modernCandidate['stamp']!.compareTo(bestModern['stamp']!) > 0)) {
        bestModern = modernCandidate;
      }
      final legacyCandidate =
          CloudBackupSlotHelpers.pickLatestBackupEntry(result.entries);
      if (legacyCandidate != null &&
          (bestLegacy == null ||
              legacyCandidate['stamp']!.compareTo(bestLegacy['stamp']!) > 0)) {
        bestLegacy = legacyCandidate;
      }
      if (result.entries.length >= result.totalCount ||
          result.entries.length < size) {
        break;
      }
      page++;
    }
    return (modern: bestModern, legacy: bestLegacy);
  }

  Future<void> pruneDualTracks(
    CloudiskSession session, {
    required String keepModernResid,
    String? keepLegacyResid,
    int keepCount = CloudBackupSlotHelpers.defaultKeepCount,
  }) async {
    final allEntries = <Map<String, dynamic>>[];
    var page = 1;
    const size = 60;
    for (var i = 0; i < 5; i++) {
      final result =
          await _cloudisk.listRes(parentId: session.rootDirId, page: page);
      allEntries.addAll(result.entries);
      if (result.entries.length >= result.totalCount ||
          result.entries.length < size) {
        break;
      }
      page++;
    }

    Future<void> deleteStale(
      List<Map<String, String>> stale,
      String label,
    ) async {
      for (final s in stale) {
        if (s['encryptedId']!.isEmpty) continue;
        try {
          await _cloudisk.deleteRes(
            resid: s['resid']!,
            encryptedId: s['encryptedId']!,
            puid: s['puid']!.isNotEmpty ? s['puid']! : session.puid,
          );
        } catch (e) {
          _logger.w('☁️ Prune $label backup ${s['resid']} failed: $e');
        }
      }
    }

    await deleteStale(
      CloudBackupSlotHelpers.pickStaleModernEntries(
        allEntries,
        keepModernResid,
        keepCount: keepCount,
      ),
      'modern',
    );
    if (keepLegacyResid != null) {
      await deleteStale(
        CloudBackupSlotHelpers.pickStaleEntries(
          allEntries,
          keepLegacyResid,
          keepCount: keepCount,
        ),
        'legacy',
      );
    }

    for (final e in allEntries) {
      final name = e['name']?.toString() ?? '';
      if (name == 'chilleast-sidecar-v2.json') {
        final resid = e['id']?.toString() ?? '';
        final encryptedId = e['encryptedId']?.toString() ?? '';
        if (resid.isNotEmpty && encryptedId.isNotEmpty) {
          try {
            await _cloudisk.deleteRes(
              resid: resid,
              encryptedId: encryptedId,
              puid: e['puid']?.toString() ?? session.puid,
            );
          } catch (_) {}
        }
      }
    }
  }
}
