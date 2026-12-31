import 'dart:convert';
import '../platform/local_file_image.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../l10n/app_localizations.dart';
import '../state/locale_provider.dart';
import '../mcp/services/mcp_tool_registry.dart';
import '../contracts/backup_contracts.dart';
import '../utils/secure_storage_helper.dart';
import 'ai_service.dart';
import 'models/ai_attachment.dart';
import 'providers/ai_memory_provider.dart';
import 'services/ai_attachment_store.dart';
import 'services/office_document_parser.dart';

/// 交互状态
enum AiAssistantStatus {
  idle,
  thinking,
  callingTool,
  success,
  error,
}

/// 用户界面展示的消息单元
class AiDisplayMessage {
  final String role; // 'user' | 'assistant'
  final String text;
  final List<AiAttachment> attachments;
  final String? toolUsed;
  final DateTime timestamp;

  /// Backwards-compatible accessor for the first image attachment path, if any.
  String? get imagePath {
    for (final a in attachments) {
      if (a.isImage) return a.path;
    }
    return null;
  }

  AiDisplayMessage({
    required this.role,
    required this.text,
    String? imagePath,
    List<AiAttachment> attachments = const [],
    this.toolUsed,
    DateTime? timestamp,
  })  : attachments = attachments.isNotEmpty
            ? attachments
            : (imagePath != null && imagePath.isNotEmpty
                ? [AiAttachment.fromLocalFile(path: imagePath)]
                : const []),
        timestamp = timestamp ?? DateTime.now();
}

/// AI 助理状态
class AiAssistantState {
  final AiAssistantStatus status;
  final List<AiChatMessage> conversationHistory;
  final List<AiDisplayMessage> displayMessages;
  final List<AiAttachment> draftAttachments;
  final String? currentToolStatus;
  final String? errorMessage;
  final String? apiKey;
  final String apiUrl;
  final String model;

  AiAssistantState({
    this.status = AiAssistantStatus.idle,
    this.conversationHistory = const [],
    this.displayMessages = const [],
    this.draftAttachments = const [],
    this.currentToolStatus,
    this.errorMessage,
    this.apiKey,
    this.apiUrl = '',
    this.model = '',
  });

  /// 空字符串代表“跟随当前默认”（默认走 Worker 中转）。
  String get resolvedApiUrl =>
      apiUrl.trim().isNotEmpty ? apiUrl.trim() : AiAssistantService.defaultApiUrl;

  String get resolvedModel =>
      model.trim().isNotEmpty ? model.trim() : AiAssistantService.defaultModel;

  bool get isLoading =>
      status == AiAssistantStatus.thinking || status == AiAssistantStatus.callingTool;

  String get effectiveApiKey {
    if (apiKey != null && apiKey!.trim().isNotEmpty) {
      return apiKey!.trim();
    }
    return AiAssistantService.defaultApiKey;
  }

  bool get hasCustomApiKey => apiKey != null && apiKey!.trim().isNotEmpty;

  bool get hasApiKey =>
      (apiKey != null && apiKey!.trim().isNotEmpty) ||
      AiAssistantService.defaultApiKey.isNotEmpty;

  /// 单轮对话最大来回数（20个来回）
  static const int maxConversationRounds = 20;

  /// 当前会话中的来回数（以 user 消息数量计算）
  int get roundCount => displayMessages.where((m) => m.role == 'user').length;

  /// 是否已达到 20 个来回上限
  bool get isRoundLimitReached => roundCount >= maxConversationRounds;

  AiAssistantState copyWith({
    AiAssistantStatus? status,
    List<AiChatMessage>? conversationHistory,
    List<AiDisplayMessage>? displayMessages,
    List<AiAttachment>? draftAttachments,
    String? currentToolStatus,
    String? errorMessage,
    String? apiKey,
    bool clearApiKey = false,
    String? apiUrl,
    String? model,
  }) {
    return AiAssistantState(
      status: status ?? this.status,
      conversationHistory: conversationHistory ?? this.conversationHistory,
      displayMessages: displayMessages ?? this.displayMessages,
      draftAttachments: draftAttachments ?? this.draftAttachments,
      currentToolStatus: currentToolStatus,
      errorMessage: errorMessage,
      apiKey: clearApiKey ? null : (apiKey ?? this.apiKey),
      apiUrl: apiUrl ?? this.apiUrl,
      model: model ?? this.model,
    );
  }
}

/// AI Assistant Notifier
class AiAssistantNotifier extends Notifier<AiAssistantState> {
  /// Feature-layer hook invoked when an image is attached to a chat message.
  static void Function(String path)? onImageAttached;

  final AiAssistantService _service = AiAssistantService();
  SecureStorageHelper get _storage => ref.read(secureStorageHelperProvider);

  @override
  AiAssistantState build() {
    Future.microtask(loadSettings);
    return AiAssistantState();
  }

  /// 加载配置：存量旧直连（硅基流动）配置自动迁移到 Worker 中转
  Future<void> loadSettings() async {
    try {
      final apiKey = await _storage.getAiApiKey();
      var apiUrl = await _storage.getAiApiUrl();
      if (AiAssistantService.isLegacyDefaultApiUrl(apiUrl)) {
        await _storage.clearAiApiUrl();
        apiUrl = null;
      }
      var model = await _storage.getAiModel();
      if (AiAssistantService.isLegacyDefaultModel(model)) {
        await _storage.clearAiModel();
        model = null;
      }
      state = state.copyWith(
        apiKey: apiKey,
        apiUrl: apiUrl,
        model: model,
      );
    } catch (_) {}
  }

  /// 更新并保存 API Key
  Future<void> setApiKey(String apiKey) async {
    await _storage.saveAiApiKey(apiKey);
    state = state.copyWith(apiKey: apiKey.trim());
    ref.read(backupDirtyNotifierProvider).markDirty();
  }

  /// 更新并保存 API URL（空字符串表示跟随默认）
  Future<void> setApiUrl(String url) async {
    if (url.trim().isNotEmpty) {
      await _storage.saveAiApiUrl(url);
    } else {
      await _storage.clearAiApiUrl();
    }
    state = state.copyWith(apiUrl: url.trim());
    ref.read(backupDirtyNotifierProvider).markDirty();
  }

  /// 更新并保存模型（空字符串表示跟随默认）
  Future<void> setModel(String model) async {
    if (model.trim().isNotEmpty) {
      await _storage.saveAiModel(model);
    } else {
      await _storage.clearAiModel();
    }
    state = state.copyWith(model: model.trim());
    ref.read(backupDirtyNotifierProvider).markDirty();
  }

  /// 保存完整设置 (URL + Model + Key)，留空表示跟随默认（Worker 中转）
  Future<void> saveFullSettings({
    required String apiUrl,
    required String model,
    required String apiKey,
  }) async {
    if (apiUrl.trim().isNotEmpty) {
      await _storage.saveAiApiUrl(apiUrl);
    } else {
      await _storage.clearAiApiUrl();
    }
    if (model.trim().isNotEmpty) {
      await _storage.saveAiModel(model);
    } else {
      await _storage.clearAiModel();
    }
    if (apiKey.trim().isNotEmpty) {
      await _storage.saveAiApiKey(apiKey);
    } else {
      await _storage.clearAiApiKey();
    }
    final trimmedKey = apiKey.trim();
    state = state.copyWith(
      apiUrl: apiUrl.trim(),
      model: model.trim(),
      apiKey: trimmedKey.isNotEmpty ? trimmedKey : null,
      clearApiKey: trimmedKey.isEmpty,
    );
    ref.read(backupDirtyNotifierProvider).markDirty();
  }

  /// 恢复默认设置
  Future<void> resetToDefaults() async {
    await _storage.clearAiApiUrl();
    await _storage.clearAiModel();
    await _storage.clearAiApiKey();
    state = state.copyWith(
      apiUrl: '',
      model: '',
      clearApiKey: true,
    );
  }

  /// 从服务器拉取可用模型列表
  Future<List<String>> fetchModels({String? apiUrl, String? apiKey}) async {
    return _service.fetchModels(
      apiKey: (apiKey != null && apiKey.trim().isNotEmpty)
          ? apiKey.trim()
          : state.effectiveApiKey,
      apiUrl: (apiUrl != null && apiUrl.trim().isNotEmpty)
          ? apiUrl.trim()
          : state.resolvedApiUrl,
    );
  }

  /// 测试与大模型服务的联通性
  Future<Duration> testConnection({
    String? apiUrl,
    String? model,
    String? apiKey,
  }) async {
    return _service.testConnection(
      apiKey: (apiKey != null && apiKey.trim().isNotEmpty)
          ? apiKey.trim()
          : state.effectiveApiKey,
      apiUrl: (apiUrl != null && apiUrl.trim().isNotEmpty)
          ? apiUrl.trim()
          : state.resolvedApiUrl,
      model: (model != null && model.trim().isNotEmpty)
          ? model.trim()
          : state.resolvedModel,
    );
  }

  /// Maximum number of attachments allowed in a single message draft.
  static const int maxDraftAttachments = 10;

  /// Adds attachments to the pending draft list (deduplicated by path).
  void addDraftAttachments(List<AiAttachment> items) {
    if (items.isEmpty) return;
    final next = List<AiAttachment>.from(state.draftAttachments);
    final existingPaths = next.map((e) => e.path).toSet();
    for (final item in items) {
      if (next.length >= maxDraftAttachments) break;
      if (existingPaths.add(item.path)) {
        next.add(item);
      }
    }
    state = state.copyWith(draftAttachments: next, errorMessage: null);
  }

  /// Removes a single pending draft attachment by [id].
  void removeDraftAttachment(String id) {
    final next = state.draftAttachments.where((a) => a.id != id).toList();
    state = state.copyWith(draftAttachments: next);
  }

  /// Clears all pending draft attachments.
  void clearDraftAttachments() {
    if (state.draftAttachments.isEmpty) return;
    state = state.copyWith(draftAttachments: const []);
  }

  /// 清空当前对话上下文（点击返回或退出时调用）
  void clearSession() {
    ref.read(aiAttachmentStoreProvider).clear();
    state = state.copyWith(
      status: AiAssistantStatus.idle,
      conversationHistory: [],
      displayMessages: [],
      draftAttachments: const [],
      currentToolStatus: null,
      errorMessage: null,
    );
  }

  AppLocalizations _getL10n() {
    final locale = ref.read(localeProvider);
    try {
      return lookupAppLocalizations(
        locale ?? WidgetsBinding.instance.platformDispatcher.locale,
      );
    } catch (_) {
      return lookupAppLocalizations(const Locale('zh'));
    }
  }

  String _getMimeType(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.bmp')) return 'image/bmp';
    return 'image/jpeg';
  }

  bool _isSending = false;

  /// 发送消息给 AI（支持多附件：图片按 Base64 Data URI，docx/xlsx 本地解析并缓存供 MCP 按需读取）。
  ///
  /// 若未显式传入 [attachments] / [imagePath]，会自动携带并消费当前 [AiAssistantState.draftAttachments]
  /// （因此悬浮气泡直接调用 `sendMessage(prompt)` 也会把附件一并发送）。
  Future<void> sendMessage(
    String text, {
    String? imagePath,
    List<AiAttachment>? attachments,
  }) async {
    final query = text.trim();
    final effectiveAttachments = <AiAttachment>[
      if (attachments != null) ...attachments,
      if (attachments == null) ...state.draftAttachments,
      if (imagePath != null && imagePath.isNotEmpty)
        AiAttachment.fromLocalFile(path: imagePath),
    ];

    if (query.isEmpty && effectiveAttachments.isEmpty) return;
    if (_isSending || state.isLoading) return;
    _isSending = true;

    try {
      if (state.isRoundLimitReached) {
        state = state.copyWith(
          status: AiAssistantStatus.error,
          errorMessage: '本轮对话已达到上限（20个来回）。请开启新对话继续交流。',
        );
        return;
      }

      final l10n = _getL10n();

      if (!state.hasApiKey) {
        state = state.copyWith(
          status: AiAssistantStatus.error,
          errorMessage: l10n.aiApiKeyNotConfigured,
        );
        return;
      }

      final hasImage = effectiveAttachments.any((a) => a.isImage);
      final hasDoc = effectiveAttachments.any((a) => a.isDocument);
      final defaultPrompt = hasDoc
          ? '请阅读并分析我发送的文件内容。'
          : (hasImage ? l10n.describeImagePrompt : '');
      final effectiveDisplayText = query.isNotEmpty ? query : defaultPrompt;

      final newHistory = List<AiChatMessage>.from(state.conversationHistory);
      final newDisplay = List<AiDisplayMessage>.from(state.displayMessages);

      // Update UI immediately and consume draft attachments so quick prompts &
      // manual sends behave identically.
      newDisplay.add(AiDisplayMessage(
        role: 'user',
        text: effectiveDisplayText,
        attachments: effectiveAttachments,
      ));

      state = state.copyWith(
        status: AiAssistantStatus.thinking,
        conversationHistory: newHistory,
        displayMessages: newDisplay,
        draftAttachments: const [],
        currentToolStatus: hasDoc ? '正在解析文档附件…' : l10n.aiThinking,
        errorMessage: null,
      );

      final attachmentStore = ref.read(aiAttachmentStoreProvider);
      final contentParts = <Map<String, dynamic>>[];
      final docContextBlocks = <String>[];

      for (final att in effectiveAttachments) {
        if (att.isImage) {
          AiAssistantNotifier.onImageAttached?.call(att.path);
          final bytes = await readLocalFileBytes(att.path);
          if (bytes != null) {
            final base64String = base64Encode(bytes);
            final mimeType = att.mimeType.startsWith('image/')
                ? att.mimeType
                : _getMimeType(att.path);
            contentParts.add({
              'type': 'image_url',
              'image_url': {
                'url': 'data:$mimeType;base64,$base64String',
              },
            });
          }
        } else if (att.isDocument) {
          final bytes = await readLocalFileBytes(att.path);
          if (bytes == null) {
            debugPrint('AI attachment read failed (bytes == null): ${att.name} path=${att.path}');
            docContextBlocks.add('【附件读取失败：${att.name}（文件不存在或无法读取）】');
            continue;
          }
          try {
            final parsed = await OfficeDocumentParser.parseInBackground(
              bytes: bytes,
              attachmentId: att.id,
              name: att.name,
              kind: att.kind,
            );
            attachmentStore.put(parsed);
            final ctx = parsed.toPromptContext();
            debugPrint(
              'AI attachment parsed: name=${att.name} kind=${att.kind.name} '
              'bytes=${bytes.length} sheets=${parsed.sheets.length} '
              'chars=${parsed.fullText.length} ctxLen=${ctx.length}',
            );
            debugPrint(
              'AI attachment ctx preview: ${ctx.length > 400 ? ctx.substring(0, 400) : ctx}',
            );
            docContextBlocks.add(ctx);
          } catch (e, st) {
            debugPrint('AI attachment parse error (${att.name}): $e\n$st');
            docContextBlocks.add('【附件解析失败：${att.name}（$e）】');
          }
        } else {
          docContextBlocks.add('【附件：${att.name}】（暂不支持解析该格式，目前支持图片、.docx 和 .xlsx）');
        }
      }

      final combinedTextBuffer = StringBuffer();
      if (docContextBlocks.isNotEmpty) {
        combinedTextBuffer.writeln(docContextBlocks.join('\n\n'));
        combinedTextBuffer.writeln();
      }
      combinedTextBuffer.write(effectiveDisplayText);
      final combinedText = combinedTextBuffer.toString().trim();

      if (contentParts.isNotEmpty) {
        contentParts.add({
          'type': 'text',
          'text': combinedText,
        });
        newHistory.add(AiChatMessage(role: 'user', content: contentParts));
      } else {
        newHistory.add(AiChatMessage(role: 'user', content: combinedText));
      }

      state = state.copyWith(
        status: AiAssistantStatus.thinking,
        conversationHistory: newHistory,
        displayMessages: newDisplay,
        currentToolStatus: l10n.aiThinking,
        errorMessage: null,
      );

      final toolRegistry = ref.read(mcpToolRegistryProvider);
      String? lastUsedTool;

      final reply = await _service.chat(
        apiKey: state.effectiveApiKey,
        apiUrl: state.resolvedApiUrl,
        model: state.resolvedModel,
        conversationHistory: newHistory,
        toolRegistry: toolRegistry,
        onToolExecuting: (toolName, statusMessage) {
          lastUsedTool = toolName;
          state = state.copyWith(
            status: AiAssistantStatus.callingTool,
            currentToolStatus: statusMessage,
          );
        },
      );

      // 追加 assistant 消息
      newHistory.add(AiChatMessage(role: 'assistant', content: reply));
      newDisplay.add(AiDisplayMessage(
        role: 'assistant',
        text: reply,
        toolUsed: lastUsedTool,
      ));

      if (lastUsedTool == 'add_memory' ||
          lastUsedTool == 'save_memory' ||
          lastUsedTool == 'delete_memory') {
        try {
          await ref.read(aiMemoryProvider.notifier).reloadFromStorage();
        } catch (_) {}
      }

      state = state.copyWith(
        status: AiAssistantStatus.success,
        conversationHistory: newHistory,
        displayMessages: newDisplay,
        currentToolStatus: null,
      );
    } catch (e) {
      state = state.copyWith(
        status: AiAssistantStatus.error,
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
        currentToolStatus: null,
      );
    } finally {
      _isSending = false;
    }
  }
}

/// Provider
final aiAssistantProvider =
    NotifierProvider<AiAssistantNotifier, AiAssistantState>(
  AiAssistantNotifier.new,
);

class AiOverlayOpenNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setOpen(bool value) => state = value;
}

/// AI 交互悬浮遮罩开关状态
final aiOverlayOpenProvider = NotifierProvider<AiOverlayOpenNotifier, bool>(
  AiOverlayOpenNotifier.new,
);
