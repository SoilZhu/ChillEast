import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../utils/app_logger.dart';

/// Cross-platform text/JSON file store (Web implementation backed by
/// `SharedPreferences`).
class TextFileStore {
  const TextFileStore({
    this.subdirectory,
    this.baseDirectory,
    this.logTag = 'Storage',
  });

  final String? subdirectory;
  final Object? baseDirectory;
  final String logTag;

  static final _logger = AppLogger.instance;

  String _storageKey(String fileName) {
    final prefix = subdirectory == null || subdirectory!.isEmpty
        ? 'web_file'
        : 'web_file:$subdirectory';
    return '$prefix:$fileName';
  }

  Future<String?> readString(String fileName) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_storageKey(fileName));
  }

  Future<dynamic> readJsonWithRecovery(String fileName) async {
    final raw = await readString(fileName);
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      return jsonDecode(raw);
    } catch (e) {
      _logger.w('[$logTag] Error decoding Web storage for $fileName: $e');
      return null;
    }
  }

  Future<void> writeString(String fileName, String content) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey(fileName), content);
  }

  Future<void> delete(String fileName) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey(fileName));
  }

  Future<void> deleteWithBackups(String fileName) => delete(fileName);

  Future<bool> exists(String fileName) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.containsKey(_storageKey(fileName));
  }

  Future<String?> resolvePathIfAvailable(String fileName) async => null;
}
