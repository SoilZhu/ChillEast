import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/ehall_provider.dart';
import '../widgets/ehall_outline_card.dart';
import 'ehall_order_detail_screen.dart';

class EhallOrdersScreen extends StatelessWidget {
  const EhallOrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('我的办件'),
          bottom: const TabBar(
            tabs: [
              Tab(text: '进行中'),
              Tab(text: '已完成'),
              Tab(text: '草稿'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _OrdersTab(status: EhallOrderStatus.ongoing),
            _OrdersTab(status: EhallOrderStatus.finished),
            _OrdersTab(status: EhallOrderStatus.draft),
          ],
        ),
      ),
    );
  }
}

class _OrdersTab extends ConsumerWidget {
  const _OrdersTab({required this.status});

  final EhallOrderStatus status;

  String _formatDate(DateTime? dt) {
    if (dt == null) return '';
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '${dt.year}-$m-$d $h:$min';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final ordersAsync = ref.watch(ehallOrdersProvider(status));

    return ordersAsync.when(
      loading: () => const AppLoadingState(label: '正在加载办件...'),
      error: (err, _) => AppErrorState(
        message: '加载办件列表失败\n$err',
        retryLabel: '重试',
        onRetry: () => ref.invalidate(ehallOrdersProvider(status)),
      ),
      data: (page) {
        if (page.data.isEmpty) {
          return const AppEmptyState(
            icon: Icons.inbox_outlined,
            title: '暂无办件记录',
          );
        }
        return RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(ehallOrdersProvider(status));
            await ref.read(ehallOrdersProvider(status).future);
          },
          child: ListView.separated(
            padding: const EdgeInsets.all(AppSpacing.lg),
            itemCount: page.data.length,
            separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.sm),
            itemBuilder: (_, i) {
              final item = page.data[i];
              final statusColor = switch (status) {
                EhallOrderStatus.ongoing => colors.info,
                EhallOrderStatus.finished => colors.success,
                EhallOrderStatus.draft => colors.textMuted,
              };
              final timeLabel = _formatDate(item.startTime ?? item.createTime);
              return EhallOutlineCard(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => EhallOrderDetailScreen(
                        orderId: item.id,
                        orderType: item.type,
                        processInstanceId: item.processInstanceId,
                        fallbackTitle: item.title,
                      ),
                    ),
                  );
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title.isNotEmpty
                                ? item.title
                                : item.serviceCatalogName,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.12),
                            borderRadius: AppRadius.button,
                          ),
                          child: Text(
                            item.flowStatusDisplayName.isNotEmpty
                                ? item.flowStatusDisplayName
                                : (status == EhallOrderStatus.finished
                                    ? '已完成'
                                    : (status == EhallOrderStatus.draft
                                        ? '草稿'
                                        : '进行中')),
                            style: textTheme.labelSmall?.copyWith(
                              color: statusColor,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        if (item.code.isNotEmpty) ...[
                          Text(
                            item.code,
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.textMuted,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                        ],
                        if (timeLabel.isNotEmpty)
                          Expanded(
                            child: Text(
                              timeLabel,
                              style: textTheme.bodySmall?.copyWith(
                                color: colors.textMuted,
                              ),
                              textAlign: TextAlign.right,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }
}
