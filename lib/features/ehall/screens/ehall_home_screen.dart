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

class EhallHomeScreen extends ConsumerStatefulWidget {
  const EhallHomeScreen({super.key});

  @override
  ConsumerState<EhallHomeScreen> createState() => _EhallHomeScreenState();
}

class _EhallHomeScreenState extends ConsumerState<EhallHomeScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String? _selectedClassifyId;
  String? _selectedDepartmentId;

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

  Future<void> _pickDepartment(List<EhallDepartment> departments) async {
    final colors = context.appColors;
    final picked = await showModalBottomSheet<String?>(
      context: context,
      backgroundColor: colors.surfaceElevated,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: AppSpacing.md),
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: colors.borderSubtle,
                borderRadius: AppRadius.button,
              ),
            ),
            ListTile(
              title: const Text('全部部门'),
              trailing: _selectedDepartmentId == null
                  ? Icon(Icons.check_rounded, color: colors.brandPrimary)
                  : null,
              onTap: () => Navigator.of(sheetCtx).pop(''),
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: departments.length,
                itemBuilder: (_, i) {
                  final d = departments[i];
                  final selected = _selectedDepartmentId == d.id;
                  return ListTile(
                    title: Text(d.displayName),
                    subtitle: d.count > 0 ? Text('${d.count} 项服务') : null,
                    trailing: selected
                        ? Icon(Icons.check_rounded, color: colors.brandPrimary)
                        : null,
                    onTap: () => Navigator.of(sheetCtx).pop(d.id),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    setState(() {
      _selectedDepartmentId = picked.isEmpty ? null : picked;
      if (_selectedDepartmentId != null) {
        _selectedClassifyId = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final homeAsync = ref.watch(ehallHomeDataProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('办事大厅'),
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
          final filtered = data.allServices.where((s) {
            if (_selectedClassifyId != null &&
                s.classifyId != _selectedClassifyId) {
              return false;
            }
            if (_selectedDepartmentId != null &&
                s.departmentId != _selectedDepartmentId) {
              return false;
            }
            if (q.isEmpty) return true;
            return s.displayName.toLowerCase().contains(q) ||
                s.departmentName.toLowerCase().contains(q) ||
                s.description.toLowerCase().contains(q) ||
                s.pinyin.toLowerCase().contains(q);
          }).toList(growable: false);

          final isFiltering = q.isNotEmpty ||
              _selectedClassifyId != null ||
              _selectedDepartmentId != null;

          final selectedDeptName = _selectedDepartmentId == null
              ? null
              : data.departments
                  .where((d) => d.id == _selectedDepartmentId)
                  .map((d) => d.displayName)
                  .firstOrNull;

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(ehallHomeDataProvider);
              await ref.read(ehallHomeDataProvider.future);
            },
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: '搜索服务名称、部门或关键词...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                    isDense: true,
                    border: const OutlineInputBorder(
                      borderRadius: AppRadius.button,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                AppCard(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const EhallOrdersScreen(),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: colors.brandPrimary.withValues(alpha: 0.12),
                          borderRadius: AppRadius.button,
                        ),
                        child: Icon(
                          Icons.assignment_outlined,
                          color: colors.brandPrimary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '我的办件',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              '进行中 ${data.indexCount.myLaunchInhand} · 全部 ${data.indexCount.myLaunchAll}',
                              style: textTheme.bodySmall?.copyWith(
                                color: colors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (data.indexCount.myLaunchInhand > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: colors.danger,
                            borderRadius: AppRadius.button,
                          ),
                          child: Text(
                            '${data.indexCount.myLaunchInhand}',
                            style: textTheme.labelSmall?.copyWith(
                              color: Theme.of(context).colorScheme.onError,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      const SizedBox(width: AppSpacing.xs),
                      Icon(Icons.chevron_right_rounded, color: colors.textMuted),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: const Text('全部'),
                        selected: _selectedClassifyId == null &&
                            _selectedDepartmentId == null,
                        onSelected: (_) => setState(() {
                          _selectedClassifyId = null;
                          _selectedDepartmentId = null;
                        }),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      ActionChip(
                        avatar: const Icon(Icons.apartment_rounded, size: 16),
                        label: Text(selectedDeptName ?? '按部门'),
                        onPressed: () => _pickDepartment(data.departments),
                      ),
                      for (final c in data.classifies) ...[
                        const SizedBox(width: AppSpacing.sm),
                        ChoiceChip(
                          label: Text(c.displayName),
                          selected: _selectedClassifyId == c.id,
                          onSelected: (_) => setState(() {
                            _selectedClassifyId =
                                _selectedClassifyId == c.id ? null : c.id;
                            _selectedDepartmentId = null;
                          }),
                        ),
                      ],
                    ],
                  ),
                ),
                if (!isFiltering && data.hotServices.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xl),
                  const AppSectionHeader(title: '热门服务'),
                  const SizedBox(height: AppSpacing.sm),
                  for (final s in data.hotServices) ...[
                    _ServiceTile(service: s, onTap: () => _openService(s)),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                ],
                const SizedBox(height: AppSpacing.xl),
                AppSectionHeader(
                  title: isFiltering ? '筛选结果 (${filtered.length})' : '全部服务 (${filtered.length})',
                ),
                const SizedBox(height: AppSpacing.sm),
                if (filtered.isEmpty)
                  const AppEmptyState(
                    icon: Icons.search_off_rounded,
                    title: '未找到匹配的服务',
                  )
                else
                  for (final s in filtered) ...[
                    _ServiceTile(service: s, onTap: () => _openService(s)),
                    const SizedBox(height: AppSpacing.sm),
                  ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ServiceTile extends StatelessWidget {
  const _ServiceTile({
    required this.service,
    required this.onTap,
  });

  final EhallServiceItem service;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    final isNativeSpecial = service.id == EhallGatewayImpl.emailApplyCatalogId ||
        service.id == EhallGatewayImpl.undergraduateLeaveCatalogId;
    final badgeLabel = isNativeSpecial
        ? '原生'
        : (service.isExternalLink ? '外部' : '流程');
    final badgeColor = isNativeSpecial
        ? colors.success
        : (service.isExternalLink ? colors.warning : colors.info);

    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.12),
              borderRadius: AppRadius.button,
            ),
            child: Icon(
              service.isExternalLink
                  ? Icons.open_in_new_rounded
                  : Icons.description_outlined,
              size: 18,
              color: badgeColor,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  service.displayName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (service.departmentName.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    service.departmentName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: badgeColor.withValues(alpha: 0.12),
              borderRadius: AppRadius.button,
            ),
            child: Text(
              badgeLabel,
              style: textTheme.labelSmall?.copyWith(
                color: badgeColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
