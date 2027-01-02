import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/plugins/plugin_manager.dart';
import '../../../core/plugins/plugin_registry_client.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';

/// Discovers community `.ceplug` plugins tagged with `topic:ceplug` on GitHub.
class PluginDiscoverScreen extends ConsumerStatefulWidget {
  const PluginDiscoverScreen({super.key});

  @override
  ConsumerState<PluginDiscoverScreen> createState() =>
      _PluginDiscoverScreenState();
}

class _PluginDiscoverScreenState extends ConsumerState<PluginDiscoverScreen> {
  List<RemotePluginRepo> _repos = const [];
  bool _loading = true;
  String? _error;
  final Set<String> _installingRepos = {};

  @override
  void initState() {
    super.initState();
    _loadRepos();
  }

  Future<void> _loadRepos({bool forceRefresh = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final client = ref.read(pluginManagerProvider.notifier).registryClient;
      final repos = await client.fetchTopicRepos(forceRefresh: forceRefresh);
      if (mounted) {
        setState(() {
          _repos = repos;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _installRepo(RemotePluginRepo repo) async {
    if (_installingRepos.contains(repo.fullName)) return;
    final l10n = context.l10n;
    final appColors = context.appColors;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('安全提示'),
        content: Text(
          '插件「${repo.name.isNotEmpty ? repo.name : repo.fullName}」来自社区（${repo.fullName}），安全性未经官方验证。请确认信任该来源后再继续安装。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(
              elevation: 0,
              backgroundColor: appColors.warning,
              foregroundColor: Theme.of(dialogContext).colorScheme.onSurface,
            ),
            child: const Text('仍要安装'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _installingRepos.add(repo.fullName));
    try {
      final manager = ref.read(pluginManagerProvider.notifier);
      final release = await manager.registryClient.fetchLatestRelease(repo.fullName);
      if (release == null) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.pluginDiscoverNoRelease)),
        );
        return;
      }
      final installed = await manager.installFromRemoteRelease(release);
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
    } finally {
      if (mounted) {
        setState(() => _installingRepos.remove(repo.fullName));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final appColors = context.appColors;
    final colorScheme = Theme.of(context).colorScheme;
    final installedPlugins = ref.watch(pluginManagerProvider).plugins;
    final installedRepos = {
      for (final p in installedPlugins)
        if (p.effectiveRepo != null) p.effectiveRepo!.toLowerCase(): p,
    };

    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(l10n.pluginDiscoverTitle),
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: theme.scaffoldBackgroundColor,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: l10n.refresh,
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loading ? null : () => _loadRepos(forceRefresh: true),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => _loadRepos(forceRefresh: true),
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? ListView(
                    padding: const EdgeInsets.all(AppSpacing.xl),
                    children: [
                      Text(
                        l10n.pluginDiscoverLoadFailed(_error!),
                        style: TextStyle(color: appColors.danger),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton(
                        onPressed: () => _loadRepos(forceRefresh: true),
                        child: Text(l10n.retry),
                      ),
                    ],
                  )
                : _repos.isEmpty
                    ? ListView(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        children: [
                          Text(
                            l10n.pluginDiscoverEmpty,
                            textAlign: TextAlign.center,
                            style: TextStyle(color: appColors.textMuted),
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(AppSpacing.lg),
                        itemCount: _repos.length + 1,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.md),
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                                vertical: AppSpacing.sm,
                              ),
                              decoration: BoxDecoration(
                                color: appColors.warning.withValues(alpha: 0.12),
                                borderRadius: AppRadius.card,
                                border: Border.all(
                                  color: appColors.warning.withValues(alpha: 0.35),
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.warning_amber_rounded,
                                    size: 16,
                                    color: appColors.warning,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Text(
                                      '社区插件由第三方维护，安全性未经官方验证，请谨慎安装。',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: colorScheme.onSurface,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }
                          final repo = _repos[index - 1];
                          final installed =
                              installedRepos[repo.fullName.toLowerCase()];
                          final isBusy =
                              _installingRepos.contains(repo.fullName);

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
                                        child: Text(
                                          repo.name.isNotEmpty
                                              ? repo.name
                                              : repo.fullName,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ),
                                      Icon(
                                        Icons.star_border_rounded,
                                        size: 16,
                                        color: appColors.textMuted,
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      Text(
                                        '${repo.stars}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: appColors.textMuted,
                                            ),
                                      ),
                                    ],
                                  ),
                                  if (repo.fullName.contains('/')) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      repo.fullName.split('/').first,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: appColors.textMuted,
                                          ),
                                    ),
                                  ],
                                  if (repo.description.isNotEmpty) ...[
                                    const SizedBox(height: AppSpacing.xs),
                                    Text(
                                      repo.description,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            color: colorScheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                  const SizedBox(height: AppSpacing.md),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      if (repo.htmlUrl.isNotEmpty)
                                        TextButton(
                                          onPressed: () {
                                            final uri =
                                                Uri.tryParse(repo.htmlUrl);
                                            if (uri != null) {
                                              launchUrl(
                                                uri,
                                                mode: LaunchMode
                                                    .externalApplication,
                                              );
                                            }
                                          },
                                          child: Text(l10n.pluginDiscoverOpenRepo),
                                        ),
                                      const SizedBox(width: AppSpacing.sm),
                                      FilledButton(
                                        onPressed: isBusy
                                            ? null
                                            : () => _installRepo(repo),
                                        style: FilledButton.styleFrom(
                                          elevation: 0,
                                          backgroundColor: appColors.brandPrimary,
                                          foregroundColor: colorScheme.onPrimary,
                                          shape: const RoundedRectangleBorder(
                                            borderRadius: AppRadius.button,
                                          ),
                                        ),
                                        child: isBusy
                                            ? const SizedBox(
                                                width: 16,
                                                height: 16,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                ),
                                              )
                                            : Text(
                                                installed != null
                                                    ? l10n.pluginDiscoverReinstall(
                                                        installed
                                                            .manifest.version,
                                                      )
                                                    : l10n.pluginDiscoverInstall,
                                              ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                        },
                      ),
      ),
    );
  }
}
