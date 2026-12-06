import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../contracts/backup_contracts.dart';
import '../models/ai_memory_item.dart';
import '../services/ai_memory_storage.dart';

class AiMemoryNotifier extends Notifier<List<AiMemoryItem>> {
  final AiMemoryStorage? _storageOverride;
  late AiMemoryStorage _storage;

  AiMemoryNotifier({AiMemoryStorage? storage}) : _storageOverride = storage;

  @override
  List<AiMemoryItem> build() {
    _storage = _storageOverride ?? ref.watch(aiMemoryStorageProvider);
    Future.microtask(loadMemories);
    return [];
  }

  Future<void> loadMemories() async {
    final list = await _storage.readMemories();
    state = list;
  }

  Future<void> reloadFromStorage() async {
    await loadMemories();
  }

  Future<AiMemoryItem> addMemory(String content, {String? category}) async {
    final item = await _storage.addMemory(content, category: category);
    await loadMemories();
    return item;
  }

  Future<bool> deleteMemory(String id) async {
    final success = await _storage.deleteMemory(id);
    if (success) {
      await loadMemories();
    }
    return success;
  }

  Future<void> clearAll() async {
    await _storage.clearAll();
    state = [];
  }
}

final aiMemoryStorageProvider = Provider<AiMemoryStorage>((ref) {
  return AiMemoryStorage(
    onDirty: () => ref.read(backupDirtyNotifierProvider).markDirty(),
  );
});

final aiMemoryProvider =
    NotifierProvider<AiMemoryNotifier, List<AiMemoryItem>>(
  AiMemoryNotifier.new,
);
