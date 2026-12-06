import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../utils/atomic_storage_helper.dart';

/// Cross-platform text/JSON file store (IO implementation backed by `File` +
/// [AtomicStorageHelper]).
class TextFileStore {
  const TextFileStore({
    this.subdirectory,
    this.baseDirectory,
    this.logTag = 'Storage',
  });

  final String? subdirectory;
  final Object? baseDirectory;
  final String logTag;

  Future<File> _resolveFile(String fileName) async {
    final base = baseDirectory is Directory
        ? baseDirectory as Directory
        : await getApplicationDocumentsDirectory();
    final basePath = subdirectory == null || subdirectory!.isEmpty
        ? base.path
        : '${base.path}/$subdirectory';
    return File('$basePath/$fileName');
  }

  Future<String?> readString(String fileName) async {
    final file = await _resolveFile(fileName);
    if (!await file.exists()) return null;
    return file.readAsString();
  }

  Future<dynamic> readJsonWithRecovery(String fileName) async {
    final file = await _resolveFile(fileName);
    return AtomicStorageHelper.readJsonWithRecovery(file, logTag: logTag);
  }

  Future<void> writeString(String fileName, String content) async {
    final file = await _resolveFile(fileName);
    await AtomicStorageHelper.atomicWriteString(file, content);
  }

  Future<void> delete(String fileName) async {
    final file = await _resolveFile(fileName);
    if (await file.exists()) {
      await file.delete();
    }
  }

  Future<void> deleteWithBackups(String fileName) async {
    final file = await _resolveFile(fileName);
    await AtomicStorageHelper.deleteWithBackups(file);
  }

  Future<bool> exists(String fileName) async {
    final file = await _resolveFile(fileName);
    return file.exists();
  }

  Future<String?> resolvePathIfAvailable(String fileName) async {
    final file = await _resolveFile(fileName);
    if (await file.exists()) return file.path;
    return null;
  }
}
