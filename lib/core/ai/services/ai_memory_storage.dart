import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import '../../utils/atomic_storage_helper.dart';
import '../../../features/cloudisk/services/cloud_backup_manager.dart';
import '../models/ai_memory_item.dart';
import 'ai_memory_prompt.dart';

/// 记忆文件存在但读取/解析失败（区别于“文件不存在 = 真的没有记忆”）。
///
/// 调用方必须把这种情况当作错误处理，绝不能返回空列表后继续写盘，
/// 否则会用空基线覆盖掉云端/本地真实记忆。
class AiMemoryReadException implements Exception {
  final String message;
  const AiMemoryReadException([this.message = '记忆文件读取失败']);

  @override
  String toString() => 'AiMemoryReadException: $message';
}

class AiMemoryStorage {
  static const String fileName = 'ai_memories.json';
  final Directory? baseDirectory;

  AiMemoryStorage({this.baseDirectory});

  Future<File> _getFile() async {
    final dir = baseDirectory ?? await getApplicationDocumentsDirectory();
    return File('${dir.path}/$fileName');
  }

  /// 读取记忆列表（按创建时间由旧到新）
  ///
  /// - 文件不存在 → 返回空列表（新用户，合法）；
  /// - 文件存在但损坏/不可读 → 抛出 [AiMemoryReadException]，
  ///   由调用方中止写操作，避免“读失败 → 空列表 → 覆盖真实数据”。
  Future<List<AiMemoryItem>> readMemories() async {
    final file = await _getFile();
    if (!await file.exists()) {
      return <AiMemoryItem>[];
    }

    final dynamic decoded;
    try {
      decoded = await AtomicStorageHelper.readJsonWithRecovery(
        file,
        logTag: 'AiMemoryStorage',
      );
    } catch (e) {
      throw AiMemoryReadException('读取失败: $e');
    }

    if (decoded == null) {
      throw const AiMemoryReadException('文件损坏且没有可用备份，已隔离原文件');
    }
    if (decoded is! List) {
      throw const AiMemoryReadException('文件格式不是数组');
    }

    return decoded
        .whereType<Map>()
        .map((e) => AiMemoryItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  static Future<void> _writeQueue = Future.value();

  Future<T> _enqueueWrite<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _writeQueue = _writeQueue.then((_) async {
      try {
        final result = await action();
        completer.complete(result);
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<void> _writeDirect(List<AiMemoryItem> memories) async {
    try {
      final file = await _getFile();
      // 兜底清洗：无论从哪个入口写入，都不允许换行/控制字符/伪造分节符号落盘。
      final sanitized = memories
          .map((e) => e.copyWith(
                content: sanitizeMemoryText(e.content),
                category: e.category == null
                    ? null
                    : sanitizeMemoryText(e.category!, maxChars: 24),
              ))
          .toList();
      final jsonList = sanitized.map((e) => e.toJson()).toList();
      await AtomicStorageHelper.atomicWriteString(file, jsonEncode(jsonList));
      CloudBackupManager.instance.markDirty();
    } catch (_) {}
  }

  /// 保存完整记忆列表
  Future<void> saveMemories(List<AiMemoryItem> memories) {
    return _enqueueWrite(() => _writeDirect(memories));
  }

  /// 添加一条记忆（自动去重并更新时间，整套读取-修改-写入在队列内串行保护）
  Future<AiMemoryItem> addMemory(String content, {String? category}) {
    // 写入前清洗：去换行/控制字符、替换可伪造提示词分节的符号、限长。
    final trimmed = sanitizeMemoryText(content.trim());
    if (trimmed.isEmpty) {
      throw ArgumentError('Memory content cannot be empty');
    }

    return _enqueueWrite(() async {
      final current = await readMemories();
      final now = DateTime.now();

      // 检查是否有高度重复或相同内容的已有记忆
      final existingIndex = current.indexWhere(
        (m) => m.content.trim().toLowerCase() == trimmed.toLowerCase(),
      );

      if (existingIndex != -1) {
        final existing = current[existingIndex];
        final updated = existing.copyWith(
          updatedAt: now,
          category: category ?? existing.category,
        );
        current[existingIndex] = updated;
        await _writeDirect(current);
        return updated;
      }

      final newItem = AiMemoryItem(
        id: 'mem_${now.millisecondsSinceEpoch}',
        content: trimmed,
        createdAt: now,
        updatedAt: now,
        category: category,
      );

      final updatedList = [...current, newItem];
      await _writeDirect(updatedList);
      return newItem;
    });
  }

  /// 根据 ID 删除记忆
  Future<bool> deleteMemory(String id) {
    return _enqueueWrite(() async {
      final current = await readMemories();
      final initialLen = current.length;
      final filtered = current.where((m) => m.id != id).toList();
      if (filtered.length != initialLen) {
        await _writeDirect(filtered);
        return true;
      }
      return false;
    });
  }

  /// 清空全部记忆
  Future<void> clearAll() {
    return _enqueueWrite(() => _writeDirect([]));
  }
}
