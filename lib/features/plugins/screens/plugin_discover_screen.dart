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
  String? _installingRepo;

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
    if (_installingRepo != null) return;
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _installingRepo = repo.fullName);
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
        setState(() => _installingRepo = null);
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

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.pluginDiscoverTitle),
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
                        itemCount: _repos.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: AppSpacing.md),
                        itemBuilder: (context, index) {
                          final repo = _repos[index];
                          final installed =
                              installedRepos[repo.fullName.toLowerCase()];
                          final isBusy = _installingRepo == repo.fullName;

                          return Card(
                            shape: const RoundedRectangleBorder(
                              borderRadius: AppRadius.card,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(AppSpacing.lg),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          repo.fullName,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium,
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
                                        onPressed: _installingRepo != null
                                            ? null
                                            : () => _installRepo(repo),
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
                            ),
                          );
                        },
                      ),
      ),
    );
  }
}
