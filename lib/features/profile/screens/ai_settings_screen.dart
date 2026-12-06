import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ai/ai_provider.dart';
import '../../../core/ai/ai_service.dart';
import '../../../core/utils/l10n_extension.dart';
import '../providers/ai_settings_controller.dart';
import '../widgets/ai_model_selection_modal.dart';
import '../widgets/ai_settings_text_field.dart';

class AiSettingsScreen extends ConsumerStatefulWidget {
  const AiSettingsScreen({super.key});

  @override
  ConsumerState<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends ConsumerState<AiSettingsScreen> {
  late final TextEditingController _apiUrlController;
  late final TextEditingController _modelController;
  late final TextEditingController _apiKeyController;

  @override
  void initState() {
    super.initState();
    final aiState = ref.read(aiAssistantProvider);
    _apiUrlController = TextEditingController(text: aiState.resolvedApiUrl);
    _modelController = TextEditingController(text: aiState.resolvedModel);
    _apiKeyController = TextEditingController(text: aiState.apiKey ?? '');
    _apiUrlController.addListener(_onFieldChanged);
    _modelController.addListener(_onFieldChanged);
    _apiKeyController.addListener(_onFieldChanged);
  }

  void _onFieldChanged() {
    ref.read(aiSettingsControllerProvider.notifier).updateConfigFlags(
          apiUrl: _apiUrlController.text,
          model: _modelController.text,
          apiKey: _apiKeyController.text,
        );
  }

  @override
  void dispose() {
    _apiUrlController.removeListener(_onFieldChanged);
    _modelController.removeListener(_onFieldChanged);
    _apiKeyController.removeListener(_onFieldChanged);
    _apiUrlController.dispose();
    _modelController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  void _showSnackBar(String message, {Color? backgroundColor, Duration? duration}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: backgroundColor,
        behavior: SnackBarBehavior.floating,
        duration: duration ?? const Duration(seconds: 4),
      ),
    );
  }

  Future<void> _saveSettings() async {
    await ref.read(aiSettingsControllerProvider.notifier).saveSettings(
          apiUrl: _apiUrlController.text,
          model: _modelController.text,
          apiKey: _apiKeyController.text,
        );
    if (!mounted) return;
    _showSnackBar(context.l10n.aiSettingsSaved);
    context.pop();
  }

  Future<void> _resetDefaults() async {
    await ref.read(aiSettingsControllerProvider.notifier).resetDefaults();
    _apiUrlController.text = AiAssistantService.defaultApiUrl;
    _modelController.text = AiAssistantService.defaultModel;
    _apiKeyController.clear();
    if (mounted) {
      _showSnackBar(context.l10n.aiSettingsResetDefaults);
    }
  }

  Future<void> _testConnection() async {
    final apiKey = _apiKeyController.text.trim();
    final aiState = ref.read(aiAssistantProvider);
    if (apiKey.isEmpty && !aiState.hasApiKey) {
      _showSnackBar(context.l10n.aiApiKeyRequired);
      return;
    }

    try {
      final latency = await ref
          .read(aiSettingsControllerProvider.notifier)
          .testConnection(
            apiUrl: _apiUrlController.text,
            model: _modelController.text,
            apiKey: apiKey,
          );
      if (mounted) {
        _showSnackBar(
          '✅ ${context.l10n.aiTestSuccess(latency.inMilliseconds)}',
          backgroundColor: const Color(0xFF09C489),
        );
      }
    } catch (e) {
      if (mounted) {
        final errorMsg = e.toString().replaceFirst('Exception: ', '');
        _showSnackBar(
          '❌ ${context.l10n.aiTestFailed(errorMsg)}',
          backgroundColor: Colors.redAccent,
        );
      }
    }
  }

  Future<void> _downloadModels({bool openDropdownAfter = false}) async {
    final apiKey = _apiKeyController.text.trim();
    final aiState = ref.read(aiAssistantProvider);
    if (apiKey.isEmpty && !aiState.hasApiKey) {
      _showSnackBar(context.l10n.aiApiKeyRequired);
      return;
    }

    try {
      final models =
          await ref.read(aiSettingsControllerProvider.notifier).fetchModels(
                apiUrl: _apiUrlController.text,
                apiKey: apiKey,
              );
      if (models.isNotEmpty) {
        _modelController.text = models.first;
      }
      if (!mounted) return;
      if (openDropdownAfter) {
        _showModelSelectionSheet(models);
      } else {
        _showSnackBar(
          models.isNotEmpty
              ? '获取成功，共 ${models.length} 个模型，已默认选择第 1 个'
              : context.l10n.aiNoModelsFound,
          backgroundColor: const Color(0xFF09C489),
        );
      }
    } catch (e) {
      if (mounted) {
        _showSnackBar(
          e.toString().replaceFirst('Exception: ', ''),
          backgroundColor: Colors.redAccent,
        );
      }
    }
  }

  void _openModelDropdown() {
    final models = ref.read(aiSettingsControllerProvider).availableModels;
    if (models.isEmpty) {
      _downloadModels(openDropdownAfter: true);
    } else {
      _showModelSelectionSheet(models);
    }
  }

  void _showModelSelectionSheet(List<String> models) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return AiModelSelectionModal(
          initialModels: models,
          selectedModel: _modelController.text.trim(),
          onModelSelected: (model) {
            _modelController.text = model;
            _showSnackBar(
              context.l10n.aiModelSelected(model),
              duration: const Duration(seconds: 2),
            );
          },
          onRefresh: () async {
            sheetContext.pop();
            await _downloadModels(openDropdownAfter: true);
          },
        );
      },
    );
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data != null && data.text != null) {
      _apiKeyController.text = data.text!.trim();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const primaryColor = Color(0xFF09C489);
    final aiState = ref.watch(aiAssistantProvider);
    final ctrlState = ref.watch(aiSettingsControllerProvider);
    final ctrl = ref.read(aiSettingsControllerProvider.notifier);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          context.l10n.agentSettings,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: isDark ? Colors.white : const Color(0xFF202124),
          fontSize: 18,
          fontWeight: FontWeight.w600,
        ),
        iconTheme: IconThemeData(
          color: isDark ? Colors.white : Colors.black87,
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AiSettingsTextField(
              controller: _apiUrlController,
              labelText: context.l10n.aiApiUrl,
              hintText: context.l10n.aiApiUrlHint,
              prefixIcon: Icons.link_rounded,
            ),
            const SizedBox(height: 18),
            AiSettingsTextField(
              controller: _modelController,
              labelText: context.l10n.aiModelName,
              hintText: context.l10n.aiModelNameHint,
              prefixIcon: Icons.memory_outlined,
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (ctrlState.isFetchingModels)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 12),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  else ...[
                    IconButton(
                      icon: const Icon(Icons.download_rounded, size: 20),
                      tooltip: context.l10n.aiFetchModels,
                      onPressed: _downloadModels,
                    ),
                    IconButton(
                      icon: const Icon(Icons.arrow_drop_down_rounded, size: 24),
                      tooltip: context.l10n.aiSelectModel,
                      onPressed: _openModelDropdown,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
            AiSettingsTextField(
              controller: _apiKeyController,
              obscureText: ctrlState.obscureApiKey,
              labelText: aiState.hasCustomApiKey
                  ? context.l10n.aiApiKeyCustom
                  : context.l10n.aiApiKeyDefault,
              hintText: context.l10n.aiApiKeyHint,
              prefixIcon: Icons.vpn_key_outlined,
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      ctrlState.obscureApiKey
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      size: 20,
                      color: isDark ? Colors.white60 : Colors.grey[600],
                    ),
                    onPressed: ctrl.toggleObscureApiKey,
                  ),
                  IconButton(
                    icon: Icon(
                      Icons.paste_rounded,
                      size: 20,
                      color: isDark ? Colors.white60 : Colors.grey[600],
                    ),
                    tooltip: context.l10n.paste,
                    onPressed: _pasteFromClipboard,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => context.push('/ai_memory'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '记忆管理',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: isDark ? Colors.white : const Color(0xFF202124),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: isDark ? Colors.white54 : Colors.grey[400],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
            if (!ctrlState.isDefaultConfig) ...[
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed:
                      ctrlState.isTestingConnection ? null : _testConnection,
                  icon: ctrlState.isTestingConnection
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.wifi_tethering_rounded, size: 20),
                  label: Text(
                    ctrlState.isTestingConnection
                        ? context.l10n.aiTestingConnection
                        : context.l10n.aiTestConnection,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: primaryColor,
                    side: const BorderSide(color: primaryColor, width: 1.2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: ctrlState.isSaving ? null : _saveSettings,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
                child: ctrlState.isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation(Colors.white),
                        ),
                      )
                    : Text(
                        context.l10n.saveSettings,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: OutlinedButton.icon(
                onPressed: _resetDefaults,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(context.l10n.resetDefaults),
                style: OutlinedButton.styleFrom(
                  foregroundColor: isDark ? Colors.white70 : Colors.grey[700],
                  side: BorderSide(
                    color: isDark ? Colors.white24 : Colors.grey[300]!,
                    width: 1,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
