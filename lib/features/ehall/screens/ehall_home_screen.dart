import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/ehall_provider.dart';
import 'ehall_orders_screen.dart';
import 'ehall_service_detail_screen.dart';

/// 办事大厅入口页（参考教务系统分组网格风格，图标与配色直接映射自 ehall 服务端字段）
class EhallHomeScreen extends ConsumerStatefulWidget {
  const EhallHomeScreen({super.key});

  @override
  ConsumerState<EhallHomeScreen> createState() => _EhallHomeScreenState();
}

class _EhallHomeScreenState extends ConsumerState<EhallHomeScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openWebHall() {
    context.push(
      '/webview',
      extra: {
        'title': '办事大厅',
        'url': AppConstants.ehallUrl,
        'userAgent': AppConstants.ehallUA,
        'showAppBar': false,
        'showWebBack': false,
      },
    );
  }

  void _openService(EhallServiceItem service) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EhallServiceDetailScreen(
          serviceId: service.id,
          initialService: service,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final homeAsync = ref.watch(ehallHomeDataProvider);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text('办事大厅'),
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: theme.scaffoldBackgroundColor,
        elevation: 0,
        actions: [
          IconButton(
            tooltip: '网页版大厅',
            icon: const Icon(Icons.open_in_browser_rounded),
            onPressed: _openWebHall,
          ),
          IconButton(
            tooltip: '刷新',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(ehallHomeDataProvider),
          ),
        ],
      ),
      body: homeAsync.when(
        loading: () => const AppLoadingState(label: '正在加载办事大厅...'),
        error: (err, _) => AppErrorState(
          message: '加载办事大厅失败\n$err',
          retryLabel: '重试',
          onRetry: () => ref.invalidate(ehallHomeDataProvider),
        ),
        data: (data) {
          final q = _query.trim().toLowerCase();
          final matched = q.isEmpty
              ? data.allServices
              : data.allServices.where((s) {
                  return s.displayName.toLowerCase().contains(q) ||
                      s.departmentName.toLowerCase().contains(q) ||
                      s.description.toLowerCase().contains(q) ||
                      s.pinyin.toLowerCase().contains(q);
                }).toList(growable: false);

          // Group services by classify order returned by ehall.
          final groups = <({String title, List<EhallServiceItem> items})>[];
          if (q.isEmpty) {
            final byClassify = <String, List<EhallServiceItem>>{};
            for (final s in matched) {
              final key = s.classifyName.isNotEmpty ? s.classifyName : '其他服务';
              byClassify.putIfAbsent(key, () => []).add(s);
            }
            for (final c in data.classifies) {
              final items = byClassify.remove(c.displayName);
              if (items != null && items.isNotEmpty) {
                groups.add((title: c.displayName, items: items));
              }
            }
            for (final entry in byClassify.entries) {
              if (entry.value.isNotEmpty) {
                groups.add((title: entry.key, items: entry.value));
              }
            }
          } else if (matched.isNotEmpty) {
            groups.add((title: '搜索结果 (${matched.length})', items: matched));
          }

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(ehallHomeDataProvider);
              await ref.read(ehallHomeDataProvider.future);
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.xl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _searchController,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: '搜索事项名称或部门...',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear_rounded, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                            )
                          : null,
                      isDense: true,
                      border: const OutlineInputBorder(
                        borderRadius: AppRadius.card,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  _EhallEntryCard(
                    title: '我的办件',
                    icon: Icons.assignment_outlined,
                    color: colors.brandPrimary,
                    trailingText: data.indexCount.myLaunchInhand > 0
                        ? '进行中 ${data.indexCount.myLaunchInhand}'
                        : '全部 ${data.indexCount.myLaunchAll}',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const EhallOrdersScreen(),
                      ),
                    ),
                  ),
                  if (q.isEmpty && data.hotServices.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xl),
                    _GroupHeader(title: '热门服务'),
                    _ServiceGrid(
                      items: data.hotServices,
                      onTap: _openService,
                    ),
                  ],
                  if (groups.isEmpty) ...[
                    const SizedBox(height: AppSpacing.xl),
                    const AppEmptyState(
                      icon: Icons.search_off_rounded,
                      title: '未找到匹配的事项',
                    ),
                  ] else
                    for (final g in groups) ...[
                      const SizedBox(height: AppSpacing.xl),
                      _GroupHeader(title: g.title),
                      _ServiceGrid(items: g.items, onTap: _openService),
                    ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
      child: Text(
        title,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
          color: colors.textMuted,
        ),
      ),
    );
  }
}

class _ServiceGrid extends StatelessWidget {
  const _ServiceGrid({
    required this.items,
    required this.onTap,
  });

  final List<EhallServiceItem> items;
  final ValueChanged<EhallServiceItem> onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 240,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 52,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return _EhallEntryCard(
          title: item.displayName,
          icon: _resolveEhallIcon(item.iconAttachment),
          color: _parseEhallColor(item.iconColor, fallback: colors.brandPrimary),
          onTap: () => onTap(item),
        );
      },
    );
  }
}

class _EhallEntryCard extends StatelessWidget {
  const _EhallEntryCard({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
    this.trailingText,
  });

  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final String? trailingText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;

    return Container(
      decoration: BoxDecoration(
        color: colors.surfaceElevated,
        borderRadius: AppRadius.card,
        border: Border.all(
          color: colors.borderSubtle,
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadius.card,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md + 2,
              vertical: 10,
            ),
            child: Row(
              children: [
                Icon(icon, color: color, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ),
                if (trailingText != null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Text(
                    trailingText!,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: colors.textMuted,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Maps ehall's CSS `iconattachment` class (FontAwesome / iconfont / rifont)
/// captured in `ehall20.hunau.edu.cn.har` to the closest Material icon.
IconData _resolveEhallIcon(String iconAttachment) {
  final cls = iconAttachment.trim().toLowerCase();
  if (cls.contains('envelope')) return Icons.mail_outline_rounded;
  if (cls.contains('speech')) return Icons.record_voice_over_outlined;
  if (cls.contains('account-card-details')) return Icons.badge_outlined;
  if (cls.contains('ri-server')) return Icons.dns_outlined;
  if (cls.contains('airballoon')) return Icons.campaign_outlined;
  if (cls.contains('leave-v')) return Icons.event_busy_outlined;
  if (cls.contains('apple-keyboard-comma')) return Icons.museum_outlined;
  if (cls.contains('record-n')) return Icons.description_outlined;
  if (cls.contains('record-v')) return Icons.fact_check_outlined;
  if (cls.contains('ri-rm-draft')) return Icons.flight_outlined;
  if (cls.contains('themeeting-n')) return Icons.tv_outlined;
  if (cls.contains('airplane-takeoff')) return Icons.flight_takeoff_rounded;
  if (cls.contains('fa-home')) return Icons.home_outlined;
  return Icons.apps_outlined;
}

/// Parses ehall's `icon_color` hex string (e.g. `#FF913E`), falling back to theme color.
Color _parseEhallColor(String raw, {required Color fallback}) {
  final cleaned = raw.trim().replaceFirst('#', '');
  if (cleaned.length == 6) {
    final value = int.tryParse('FF$cleaned', radix: 16);
    if (value != null) return Color(value);
  } else if (cleaned.length == 8) {
    final value = int.tryParse(cleaned, radix: 16);
    if (value != null) return Color(value);
  }
  return fallback;
}
