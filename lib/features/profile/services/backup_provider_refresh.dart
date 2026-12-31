import '../../../core/ai/ai_provider.dart';
import '../../../core/ai/providers/ai_memory_provider.dart';
import '../../../core/services/home_widget_service.dart';
import '../../../core/state/locale_provider.dart';
import '../providers/appearance_provider.dart';
import '../providers/profile_hooks.dart';
import '../providers/settings_provider.dart';

/// 备份写回后的 Provider 刷新（导入 / 云端下拉共用），界面立即生效。
class BackupProviderRefresh {
  static Future<void> refreshAfterRestore(
    dynamic ref,
    Map<String, dynamic> backup,
  ) async {
    final settings = backup['settings'] is Map
        ? backup['settings'] as Map
        : const {};
    final langCode = settings['languageCode'];
    if (langCode is String) {
      try {
        await ref.read(localeProvider.notifier).setLocaleByCode(langCode);
      } catch (_) {}
    }
    try {
      await ref.read(settingsProvider.notifier).reload();
    } catch (_) {}
    try {
      await ref.read(appearanceProvider.notifier).reload();
    } catch (_) {}
    try {
      await ref.read(aiAssistantProvider.notifier).loadSettings();
    } catch (_) {}
    try {
      await ref.read(aiMemoryProvider.notifier).reloadFromStorage();
    } catch (_) {}

    // 刷新其他业务 feature（homework / exam / timetable / workspace 等）
    try {
      final List<BackupExtraRefreshHook> hooks =
          ref.read(profileBackupExtraRefreshHooksProvider);
      for (final hook in hooks) {
        try {
          await hook(ref, backup);
        } catch (_) {}
      }
    } catch (_) {}

    // 所有业务 Provider 刷新后再同步桌面小组件，避免刷到旧快照
    try {
      await HomeWidgetService().syncWidgets();
    } catch (_) {}
  }
}
