import 'dart:convert';

import '../../../../core/platform/text_file_store.dart';
import 'backup_contributor.dart';
import 'backup_storage_utils.dart';

/// Exports and merges manual homework, manual non-expired exam records, and
/// expired exam IDs while preserving locally scraped items.
class HomeworkExamBackupContributor extends BackupContributor {
  const HomeworkExamBackupContributor();

  static const String _homeworkFile = 'homework_list.json';
  static const String _examFile = 'exam_schedule_list.json';
  static const String _expiredExamIdsFile = 'expired_exam_ids.json';

  @override
  String get id => 'homework_exam';

  @override
  Set<String> get knownLocalDataKeys => const {
        'homeworkList',
        'examList',
        'manualExamList',
        'expiredExamIds',
        'deletedRecords',
      };

  @override
  Future<void> exportLocalData(
    BackupContext context,
    Map<String, dynamic> localData,
  ) async {
    localData['homeworkList'] =
        await BackupStorageUtils.readManualRecords(_homeworkFile);

    final todayStart = _todayStart();
    localData['examList'] = await BackupStorageUtils.readManualRecords(
      _examFile,
      extraFilter: (item) => _isNotExpired(item, todayStart),
    );
    localData['expiredExamIds'] =
        await BackupStorageUtils.readDocFileJson(_expiredExamIdsFile);
  }

  @override
  Future<void> importLocalData(
    BackupContext context,
    Map<String, dynamic> localData,
  ) async {
    await BackupStorageUtils.mergeManualRecords(
      fileName: _homeworkFile,
      cloudRecords: localData['homeworkList'],
    );

    final todayStart = _todayStart();
    await BackupStorageUtils.mergeManualRecords(
      fileName: _examFile,
      cloudRecords: localData['examList'] ?? localData['manualExamList'],
      manualFilter: (item) => _isNotExpired(item, todayStart),
      finalFilter: (item) => _isNotExpired(item, todayStart),
    );

    final cloudExpired = localData['expiredExamIds'];
    if (cloudExpired is List) {
      final merged = <String>{};
      final localRaw =
          await BackupStorageUtils.readDocFileJson(_expiredExamIdsFile);
      if (localRaw is List) {
        merged.addAll(localRaw.map((e) => e.toString()));
      }
      merged.addAll(cloudExpired.map((e) => e.toString()));
      await const TextFileStore()
          .writeString(_expiredExamIdsFile, jsonEncode(merged.toList()));
    }
  }

  static DateTime _todayStart() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  static bool _isNotExpired(Map<String, dynamic> item, DateTime todayStart) {
    try {
      final timeStr = (item['time'] ?? item['startTime']) as String?;
      if (timeStr == null) return true;
      final t = DateTime.parse(timeStr);
      return !t.isBefore(todayStart);
    } catch (_) {
      return true;
    }
  }
}
