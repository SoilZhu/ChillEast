import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/plugins/plugin_manager.dart';
import '../../../core/plugins/plugin_registry_client.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';

/// Scrollable community plugin list rendered in the header slot of
/// [CloudSyncStepPage] so the onboarding page matches the shared layout.
class OnboardingPluginList extends ConsumerStatefulWidget {
  const OnboardingPluginList({super.key});

  @override
  ConsumerState<OnboardingPluginList> createState() =>
      _OnboardingPluginListState();
}

class _OnboardingPluginListState extends ConsumerState<OnboardingPluginList> {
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
    final displayName = repo.name.isNotEmpty ? repo.name : repo.fullName;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('安全提示'),
        content: Text(
          '插件「$displayName」来自社区（${repo.fullName}），安全性未经官方验证。请确认信任该来源后再继续安装。',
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
      final release =
          await manager.registryClient.fetchLatestRelease(repo.fullName);
      if (release == null) {
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.pluginDiscoverNoRelease)),
        );
        return;
      }
      final installed = await manager.installFromRemoteRelease(release);
      messenger.showSnackBar(
        SnackBar(
          content:
              Text(l10n.pluginManagerInstallSuccess(installed.manifest.name)),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.pluginManagerInstallFailed(e.toString()))),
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

    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              l10n.pluginDiscoverLoadFailed(_error!),
              textAlign: TextAlign.center,
              style: TextStyle(color: appColors.danger),
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(
              onPressed: () => _loadRepos(forceRefresh: true),
              child: Text(l10n.retry),
            ),
          ],
        ),
      );
    }
    if (_repos.isEmpty) {
      return Center(
        child: Text(
          l10n.pluginDiscoverEmpty,
          textAlign: TextAlign.center,
          style: TextStyle(color: appColors.textMuted),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadRepos(forceRefresh: true),
      child: ListView.separated(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        itemCount: _repos.length,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) {
          final repo = _repos[index];
          final installed = installedRepos[repo.fullName.toLowerCase()];
          final isBusy = _installingRepos.contains(repo.fullName);
          final owner =
              repo.fullName.contains('/') ? repo.fullName.split('/').first : '';

          return Container(
            decoration: BoxDecoration(
              color: appColors.surfaceElevated,
              borderRadius: AppRadius.card,
              border: Border.all(
                color: appColors.borderSubtle,
                width: 1,
              ),
            ),
            padding: const EdgeInsets.all(AppSpacing.md),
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
                            repo.name.isNotEmpty ? repo.name : repo.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w600),
                          ),
                          if (owner.isNotEmpty)
                            Text(
                              owner,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: appColors.textMuted),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    FilledButton(
                      onPressed: isBusy ? null : () => _installRepo(repo),
                      style: FilledButton.styleFrom(
                        elevation: 0,
                        backgroundColor: appColors.brandPrimary,
                        foregroundColor: colorScheme.onPrimary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                        minimumSize: const Size(0, 34),
                        shape: const RoundedRectangleBorder(
                          borderRadius: AppRadius.button,
                        ),
                      ),
                      child: isBusy
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              installed != null
                                  ? l10n.pluginDiscoverReinstall(
                                      installed.manifest.version,
                                    )
                                  : l10n.pluginDiscoverInstall,
                              style: const TextStyle(fontSize: 13),
                            ),
                    ),
                  ],
                ),
                if (repo.description.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    repo.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
