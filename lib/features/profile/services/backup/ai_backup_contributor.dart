import '../../../../core/ai/ai_service.dart';
import 'backup_contributor.dart';
import 'backup_storage_utils.dart';

/// Exports and restores AI assistant settings (via SecureStorage, excluding the
/// built-in default API key) and local AI memory records.
class AiBackupContributor extends BackupContributor {
  const AiBackupContributor();

  static const Set<String> knownAiKeys = {
    'apiUrl',
    'model',
    'apiKey',
    'hasCustomApiKey',
  };

  @override
  String get id => 'ai';

  @override
  Set<String> get knownSettingsKeys => const {'ai'};

  @override
  Set<String> get nestedUnknownSettingsKeys => const {'ai'};

  @override
  Set<String> get knownLocalDataKeys => const {'aiMemories'};

  @override
  Future<void> exportSettings(
    BackupContext context,
    Map<String, dynamic> settings,
  ) async {
    String? aiApiUrl;
    String? aiModel;
    String? aiApiKey;
    var aiHasCustomKey = false;
    try {
      final secure = context.secureStorage;
      aiApiUrl = await secure.getAiApiUrl();
      aiModel = await secure.getAiModel();
      final key = await secure.getAiApiKey();
      aiHasCustomKey = key != null && key.isNotEmpty;
      // 只导出用户自定义、且与 App 内置默认 Key 不同的 Key。
      // SecureStorage 里存的本就是用户填写值；若用户把默认 Key 原样
      // 填进去，则视为默认，不写入备份。
      if (aiHasCustomKey && key != AiAssistantService.defaultApiKey) {
        aiApiKey = key;
      }
    } catch (_) {}

    settings['ai'] = {
      'apiUrl': aiApiUrl,
      'model': aiModel,
      // 自定义 Key（与默认 Key 相同时为 null，不导出默认 Key）
      'apiKey': aiApiKey,
      'hasCustomApiKey': aiHasCustomKey,
    };
  }

  @override
  Future<void> exportLocalData(
    BackupContext context,
    Map<String, dynamic> localData,
  ) async {
    localData['aiMemories'] =
        await BackupStorageUtils.readDocFileJson('ai_memories.json');
  }

  @override
  Future<void> importSettings(
    BackupContext context,
    Map<String, dynamic> settings,
  ) async {
    final ai = settings['ai'] is Map
        ? Map<String, dynamic>.from(settings['ai'] as Map)
        : null;
    if (ai == null) return;

    final secure = context.secureStorage;
    if (ai.containsKey('apiUrl')) {
      final v = BackupStorageUtils.asStringOrNull(ai['apiUrl']);
      if (v != null && v.isNotEmpty) {
        await secure.saveAiApiUrl(v);
      }
    }
    if (ai.containsKey('model')) {
      final v = BackupStorageUtils.asStringOrNull(ai['model']);
      if (v != null && v.isNotEmpty) {
        await secure.saveAiModel(v);
      }
    }
    if (ai.containsKey('apiKey')) {
      final v = BackupStorageUtils.asStringOrNull(ai['apiKey']);
      if (v != null &&
          v.isNotEmpty &&
          v != AiAssistantService.defaultApiKey) {
        await secure.saveAiApiKey(v);
      }
    }
  }

  @override
  Future<void> importLocalData(
    BackupContext context,
    Map<String, dynamic> localData,
  ) async {
    await BackupStorageUtils.writeDocFile(
        'ai_memories.json', localData, 'aiMemories');
  }

  @override
  void extractUnknownSettings(
    Map<dynamic, dynamic> rawSettings,
    Map<String, dynamic> unknownSettings,
  ) {
    BackupStorageUtils.extractNestedUnknownKeys(
      parent: rawSettings,
      key: 'ai',
      knownKeys: knownAiKeys,
      target: unknownSettings,
    );
  }

  @override
  void mergeUnknownSettings(
    Map<String, dynamic> baseSettings,
    Map<dynamic, dynamic> unknownSettings,
  ) {
    BackupStorageUtils.mergeNestedUnknownKeys(
      baseParent: baseSettings,
      unknownParent: unknownSettings,
      key: 'ai',
    );
  }
}
