import 'dart:convert';
import '../../../core/platform/text_file_store.dart';
import 'package:chilleast_core/chilleast_core.dart';

class HomeworkStorage {
  static const String _fileName = 'homework_list.json';
  final void Function()? onDirty;

  HomeworkStorage({this.onDirty});

  static const _store = TextFileStore(logTag: 'HomeworkStorage');

  Future<void> saveHomeworkList(List<HomeworkModel> homeworks) async {
    try {
      final jsonList = homeworks.map((h) => h.toJson()).toList();
      await _store.writeString(_fileName, jsonEncode(jsonList));
      onDirty?.call();
    } catch (e) {
      // 忽略
    }
  }

  Future<List<HomeworkModel>> readHomeworkList() async {
    try {
      final decoded = await _store.readJsonWithRecovery(_fileName);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((j) => HomeworkModel.fromJson(Map<String, dynamic>.from(j)))
            .toList();
      }
      return [];
    } catch (e) {
      return [];
    }
  }

  Future<void> deleteHomeworkList() async {
    try {
      await _store.deleteWithBackups(_fileName);
    } catch (e) {
      // 忽略
    }
  }
}
