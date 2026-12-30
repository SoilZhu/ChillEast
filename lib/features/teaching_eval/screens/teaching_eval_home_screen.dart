import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/utils/l10n_extension.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/teaching_eval_provider.dart';
import '../widgets/eval_card.dart';
import 'teaching_eval_detail_screen.dart';
import 'teaching_eval_form_screen.dart';

class TeachingEvalHomeScreen extends ConsumerStatefulWidget {
  const TeachingEvalHomeScreen({super.key});

  @override
  ConsumerState<TeachingEvalHomeScreen> createState() =>
      _TeachingEvalHomeScreenState();
}

class _TeachingEvalHomeScreenState
    extends ConsumerState<TeachingEvalHomeScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _openWebFallback() {
    context.push(
      '/webview',
      extra: {
        'title': context.l10n.funcTeachingEval,
        'url': AppConstants.teachingEvalUrl,
        'showAppBar': true,
        'showWebBack': true,
      },
    );
  }

  Future<void> _openForm({
    required TeachingEvalTaskSummary task,
    required TeachingEvalItem initialItem,
    required List<TeachingEvalItem> queue,
  }) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => TeachingEvalFormScreen(
          task: task,
          initialItem: initialItem,
          evaluableQueue: queue,
        ),
      ),
    );
    if (!mounted) return;
    await ref.read(teachingEvalOverviewProvider.notifier).refresh();
  }

  void _openDetail(TeachingEvalTaskSummary task, TeachingEvalItem item) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => TeachingEvalDetailScreen(task: task, item: item),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final asyncOverview = ref.watch(teachingEvalOverviewProvider);

    return AppPageScaffold(
      title: l10n.funcTeachingEval,
      actions: [
        IconButton(
          tooltip: l10n.teachingEvalOpenWeb,
          icon: const Icon(Icons.open_in_browser_outlined),
          onPressed: _openWebFallback,
        ),
      ],
      bottom: TabBar(
        controller: _tabController,
        tabs: [
          Tab(text: l10n.teachingEvalTabPending),
          Tab(text: l10n.teachingEvalTabCompleted),
        ],
      ),
      body: asyncOverview.when(
        loading: () => const AppLoadingState(),
        error: (err, _) => AppErrorState(
          message: err.toString(),
          onRetry: () =>
              ref.read(teachingEvalOverviewProvider.notifier).refresh(),
        ),
        data: (overview) {
          final task = overview.selectedTask;
          if (task == null) {
            return AppEmptyState(
              icon: Icons.task_alt_outlined,
              title: l10n.teachingEvalNoTasks,
              action: TextButton.icon(
                onPressed: _openWebFallback,
                icon: const Icon(Icons.open_in_browser_outlined),
                label: Text(l10n.teachingEvalOpenWeb),
              ),
            );
          }

          final now = DateTime.now();
          final evaluableQueue = overview.evaluableItemsAt(now);

          return TabBarView(
            controller: _tabController,
            children: [
              _ItemList(
                items: overview.pendingItems,
                emptyTitle: l10n.teachingEvalAllDone,
                emptyIcon: Icons.check_circle_outline,
                onRefresh: () => ref
                    .read(teachingEvalOverviewProvider.notifier)
                    .refresh(),
                onTapItem: (item) {
                  final status = item.windowStatusAt(now);
                  if (status != TeachingEvalWindowStatus.open) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          status == TeachingEvalWindowStatus.upcoming
                              ? l10n.teachingEvalNotStarted
                              : l10n.teachingEvalClosed,
                        ),
                        behavior: SnackBarBehavior.floating,
                      ),
                    );
                    return;
                  }
                  _openForm(
                    task: task,
                    initialItem: item,
                    queue: evaluableQueue,
                  );
                },
              ),
              _ItemList(
                items: overview.completedItems,
                emptyTitle: l10n.teachingEvalNoCompleted,
                emptyIcon: Icons.history_outlined,
                onRefresh: () => ref
                    .read(teachingEvalOverviewProvider.notifier)
                    .refresh(),
                onTapItem: (item) => _openDetail(task, item),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ItemList extends StatelessWidget {
  const _ItemList({
    required this.items,
    required this.emptyTitle,
    required this.emptyIcon,
    required this.onRefresh,
    required this.onTapItem,
  });

  final List<TeachingEvalItem> items;
  final String emptyTitle;
  final IconData emptyIcon;
  final Future<void> Function() onRefresh;
  final ValueChanged<TeachingEvalItem> onTapItem;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          children: [
            const SizedBox(height: AppSpacing.xxl),
            AppEmptyState(icon: emptyIcon, title: emptyTitle),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        padding: const EdgeInsets.all(AppSpacing.lg),
        itemCount: items.length,
        separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) {
          final item = items[index];
          return _EvalItemCard(
            item: item,
            windowStatus: item.windowStatusAt(now),
            onTap: () => onTapItem(item),
          );
        },
      ),
    );
  }
}

class _EvalItemCard extends StatelessWidget {
  const _EvalItemCard({
    required this.item,
    required this.windowStatus,
    required this.onTap,
  });

  final TeachingEvalItem item;
  final TeachingEvalWindowStatus windowStatus;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;

    final String? statusLabel;
    final Color? statusColor;
    if (item.isAnswered) {
      statusLabel = l10n.teachingEvalStatusDone;
      statusColor = colors.success;
    } else if (windowStatus == TeachingEvalWindowStatus.upcoming) {
      statusLabel = l10n.teachingEvalStatusUpcoming;
      statusColor = colors.warning;
    } else if (windowStatus == TeachingEvalWindowStatus.closed) {
      statusLabel = l10n.teachingEvalStatusClosed;
      statusColor = colors.textMuted;
    } else {
      statusLabel = null;
      statusColor = null;
    }

    return EvalCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.courseName,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  [
                    if (item.teacherName.isNotEmpty) item.teacherName,
                    if (item.className.isNotEmpty) item.className,
                  ].join(' · '),
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.textMuted,
                  ),
                ),
                if (item.startTime != null && !item.isAnswered) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '${_fmtDate(item.startTime!)} ~ ${item.endTime != null ? _fmtDate(item.endTime!) : ''}',
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (statusLabel != null && statusColor != null) ...[
            const SizedBox(width: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: AppRadius.card,
              ),
              child: Text(
                statusLabel,
                style: textTheme.labelSmall?.copyWith(
                  color: statusColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _fmtDate(DateTime dt) =>
      '${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
}
