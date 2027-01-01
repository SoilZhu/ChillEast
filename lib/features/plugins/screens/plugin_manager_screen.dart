import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/plugins/plugin_manifest.dart';
import '../../../core/plugins/plugin_manager.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../../core/widgets/brand_switch.dart';

/// Management screen for importing, inspecting, toggling, and uninstalling
/// hot-pluggable `.ceplug` / `.zip` plugins.
class PluginManagerScreen extends ConsumerWidget {
  const PluginManagerScreen({super.key});

  Future<void> _importPlugin(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.any,
      );
      final path = result?.files.single.path;
      if (path == null || path.isEmpty) return;

      final installed = await ref
          .read(pluginManagerProvider.notifier)
          .installFromFile(File(path));
      messenger.showSnackBar(
        SnackBar(
          content: Text(l10n.pluginManagerInstallSuccess(installed.manifest.name)),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(l10n.pluginManagerInstallFailed(e.toString())),
        ),
      );
    }
  }

  Future<void> _confirmUninstall(
    BuildContext context,
    WidgetRef ref,
    InstalledPlugin plugin,
  ) async {
    final l10n = context.l10n;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.pluginManagerUninstallTitle),
        content: Text(l10n.pluginManagerUninstallConfirm(plugin.manifest.name)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.pluginManagerUninstall),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref
          .read(pluginManagerProvider.notifier)
          .uninstall(plugin.manifest.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(pluginManagerProvider);
    final l10n = context.l10n;
    final colorScheme = Theme.of(context).colorScheme;
    final appColors = context.appColors;

    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(l10n.pluginManagerTitle),
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: theme.scaffoldBackgroundColor,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: l10n.pluginManagerImport,
            icon: const Icon(Icons.file_upload_outlined),
            onPressed: () => _importPlugin(context, ref),
          ),
          IconButton(
            tooltip: l10n.pluginDiscoverTitle,
            icon: const Icon(Icons.add_rounded),
            onPressed: () => context.push('/plugin_discover'),
          ),
        ],
      ),
      body: state.plugins.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.extension_outlined,
                      size: 48,
                      color: appColors.textMuted,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      l10n.pluginManagerEmptyTitle,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      l10n.pluginManagerEmptyDesc,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: appColors.textMuted,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    FilledButton.icon(
                      onPressed: () => _importPlugin(context, ref),
                      style: FilledButton.styleFrom(
                        elevation: 0,
                        backgroundColor: appColors.brandPrimary,
                        foregroundColor: colorScheme.onPrimary,
                        shape: const RoundedRectangleBorder(
                          borderRadius: AppRadius.button,
                        ),
                      ),
                      icon: const Icon(Icons.file_upload_outlined),
                      label: Text(l10n.pluginManagerImport),
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              padding: const EdgeInsets.all(AppSpacing.lg),
              itemCount: state.plugins.length,
              separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
              itemBuilder: (context, index) {
                final plugin = state.plugins[index];
                final manifest = plugin.manifest;
                final permsText = manifest.permissions.isEmpty
                    ? l10n.pluginManagerNoPermissions
                    : manifest.permissions.map((e) => e.value).join(', ');

                return Container(
                  decoration: BoxDecoration(
                    color: appColors.surfaceElevated,
                    borderRadius: AppRadius.card,
                    border: Border.all(
                      color: appColors.borderSubtle,
                      width: 1,
                    ),
                  ),
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${manifest.name}  v${manifest.version}',
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    manifest.id,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(color: appColors.textMuted),
                                  ),
                                ],
                              ),
                            ),
                            BrandSwitch(
                              value: plugin.enabled,
                              semanticLabel: manifest.name,
                              onChanged: (value) => ref
                                  .read(pluginManagerProvider.notifier)
                                  .setEnabled(manifest.id, value),
                            ),
                          ],
                        ),
                        if (manifest.description.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Text(
                            manifest.description,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ],
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          '${l10n.pluginManagerPermissions}: $permsText',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                        if (manifest.allowedDomains.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            '${l10n.pluginManagerDomains}: ${manifest.allowedDomains.join(', ')}',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ],
                        if (manifest.allowedSchemes.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            '${l10n.pluginManagerSchemes}: ${manifest.allowedSchemes.join(', ')}',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ],
                        if (plugin.effectiveRepo != null) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'GitHub: ${plugin.effectiveRepo}',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: appColors.textMuted),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          l10n.pluginManagerScanRules(manifest.scanRules.length),
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () =>
                                  _confirmUninstall(context, ref, plugin),
                              style: TextButton.styleFrom(
                                foregroundColor: appColors.danger,
                              ),
                              child: Text(l10n.pluginManagerUninstall),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            FilledButton(
                              onPressed: plugin.enabled
                                  ? () => context.push(
                                        '/plugin_runtime',
                                        extra: {'pluginId': manifest.id},
                                      )
                                  : null,
                              style: FilledButton.styleFrom(
                                elevation: 0,
                                backgroundColor: appColors.brandPrimary,
                                foregroundColor: colorScheme.onPrimary,
                                shape: const RoundedRectangleBorder(
                                  borderRadius: AppRadius.button,
                                ),
                              ),
                              child: Text(l10n.pluginManagerOpen),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
              },
            ),
    );
  }
}
