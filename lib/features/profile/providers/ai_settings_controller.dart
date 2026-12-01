import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ai/ai_provider.dart';
import '../../../core/ai/ai_service.dart';

class AiSettingsControllerState {
  final bool obscureApiKey;
  final bool isSaving;
  final bool isFetchingModels;
  final bool isTestingConnection;
  final List<String> availableModels;
  final bool isDefaultConfig;

  const AiSettingsControllerState({
    this.obscureApiKey = true,
    this.isSaving = false,
    this.isFetchingModels = false,
    this.isTestingConnection = false,
    this.availableModels = const [],
    this.isDefaultConfig = true,
  });

  AiSettingsControllerState copyWith({
    bool? obscureApiKey,
    bool? isSaving,
    bool? isFetchingModels,
    bool? isTestingConnection,
    List<String>? availableModels,
    bool? isDefaultConfig,
  }) {
    return AiSettingsControllerState(
      obscureApiKey: obscureApiKey ?? this.obscureApiKey,
      isSaving: isSaving ?? this.isSaving,
      isFetchingModels: isFetchingModels ?? this.isFetchingModels,
      isTestingConnection: isTestingConnection ?? this.isTestingConnection,
      availableModels: availableModels ?? this.availableModels,
      isDefaultConfig: isDefaultConfig ?? this.isDefaultConfig,
    );
  }
}

final aiSettingsControllerProvider = NotifierProvider.autoDispose<
    AiSettingsController, AiSettingsControllerState>(
  AiSettingsController.new,
);

class AiSettingsController
    extends AutoDisposeNotifier<AiSettingsControllerState> {
  @override
  AiSettingsControllerState build() {
    final aiState = ref.read(aiAssistantProvider);
    final isDefault = _computeIsDefault(
      apiUrl: aiState.resolvedApiUrl,
      model: aiState.resolvedModel,
      apiKey: aiState.apiKey ?? '',
    );
    return AiSettingsControllerState(isDefaultConfig: isDefault);
  }

  static bool _computeIsDefault({
    required String apiUrl,
    required String model,
    required String apiKey,
  }) {
    final u = apiUrl.trim();
    final m = model.trim();
    final k = apiKey.trim();
    final isDefaultUrl = u.isEmpty || u == AiAssistantService.defaultApiUrl;
    final isDefaultModel = m.isEmpty || m == AiAssistantService.defaultModel;
    final isDefaultKey = k.isEmpty;
    return isDefaultUrl && isDefaultModel && isDefaultKey;
  }

  void updateConfigFlags({
    required String apiUrl,
    required String model,
    required String apiKey,
  }) {
    final next = _computeIsDefault(
      apiUrl: apiUrl,
      model: model,
      apiKey: apiKey,
    );
    if (next != state.isDefaultConfig) {
      state = state.copyWith(isDefaultConfig: next);
    }
  }

  void toggleObscureApiKey() {
    state = state.copyWith(obscureApiKey: !state.obscureApiKey);
  }

  Future<void> saveSettings({
    required String apiUrl,
    required String model,
    required String apiKey,
  }) async {
    state = state.copyWith(isSaving: true);
    try {
      await ref.read(aiAssistantProvider.notifier).saveFullSettings(
            apiUrl: apiUrl.trim(),
            model: model.trim(),
            apiKey: apiKey.trim(),
          );
    } finally {
      state = state.copyWith(isSaving: false);
    }
  }

  Future<void> resetDefaults() async {
    await ref.read(aiAssistantProvider.notifier).resetToDefaults();
    state = state.copyWith(
      availableModels: const [],
      isDefaultConfig: true,
    );
  }

  Future<Duration> testConnection({
    required String apiUrl,
    required String model,
    required String apiKey,
  }) async {
    state = state.copyWith(isTestingConnection: true);
    try {
      return await ref.read(aiAssistantProvider.notifier).testConnection(
            apiUrl: apiUrl.trim(),
            model: model.trim(),
            apiKey: apiKey.trim(),
          );
    } finally {
      state = state.copyWith(isTestingConnection: false);
    }
  }

  Future<List<String>> fetchModels({
    required String apiUrl,
    required String apiKey,
  }) async {
    state = state.copyWith(isFetchingModels: true);
    try {
      final models = await ref.read(aiAssistantProvider.notifier).fetchModels(
            apiUrl: apiUrl.trim(),
            apiKey: apiKey.trim(),
          );
      state = state.copyWith(availableModels: models);
      return models;
    } finally {
      state = state.copyWith(isFetchingModels: false);
    }
  }
}
