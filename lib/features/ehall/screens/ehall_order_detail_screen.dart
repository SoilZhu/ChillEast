import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/ehall_provider.dart';

class EhallOrderDetailScreen extends ConsumerWidget {
  const EhallOrderDetailScreen({
    super.key,
    required this.orderId,
    required this.orderType,
    this.processInstanceId = '',
    this.fallbackTitle = '',
  });

  final String orderId;
  final String orderType;
  final String processInstanceId;
  final String fallbackTitle;

  String _formatFieldValue(dynamic value) {
    if (value == null) return '';
    if (value is Map) {
      return (value['display_name'] ?? value['name'] ?? value['title'] ?? '')
          .toString()
          .trim();
    }
    if (value is List) {
      return value.map(_formatFieldValue).where((e) => e.isNotEmpty).join('、');
    }
    return value.toString().trim();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final key = (
      orderId: orderId,
      orderType: orderType,
      processInstanceId: processInstanceId,
    );
    final detailAsync = ref.watch(ehallOrderDetailProvider(key));

    return Scaffold(
      appBar: AppBar(
        title: Text(fallbackTitle.isNotEmpty ? fallbackTitle : '办件详情'),
        actions: [
          IconButton(
            tooltip: '刷新',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(ehallOrderDetailProvider(key)),
          ),
        ],
      ),
      body: detailAsync.when(
        loading: () => const AppLoadingState(label: '正在加载办件详情...'),
        error: (err, _) => AppErrorState(
          message: '加载办件详情失败\n$err',
          retryLabel: '重试',
          onRetry: () => ref.invalidate(ehallOrderDetailProvider(key)),
        ),
        data: (detail) {
          final visibleFields = detail.components
              .where(
                (c) =>
                    !c.hidden &&
                    c.editor != 'group' &&
                    c.editor != 'label' &&
                    c.label.isNotEmpty,
              )
              .map((c) => (label: c.label, value: _formatFieldValue(detail.data[c.name])))
              .where((entry) => entry.value.isNotEmpty)
              .toList(growable: false);

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      detail.title.isNotEmpty ? detail.title : fallbackTitle,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (detail.code.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '工单号：${detail.code}',
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (detail.phases.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                const AppSectionHeader(title: '流程进度'),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  child: Column(
                    children: [
                      for (var i = 0; i < detail.phases.length; i++) ...[
                        _PhaseRow(
                          phase: detail.phases[i],
                          isLast: i == detail.phases.length - 1,
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              if (visibleFields.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                const AppSectionHeader(title: '表单信息'),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  child: Column(
                    children: [
                      for (final f in visibleFields)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: AppSpacing.xs,
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(
                                width: 100,
                                child: Text(
                                  f.label,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colors.textMuted,
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Text(f.value, style: textTheme.bodyMedium),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              if (detail.activeLogGroups.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                const AppSectionHeader(title: '审批与动态'),
                const SizedBox(height: AppSpacing.sm),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final group in detail.activeLogGroups) ...[
                        Text(
                          group.date,
                          style: textTheme.labelMedium?.copyWith(
                            color: colors.brandPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        for (final entry in group.entries) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: AppSpacing.xs,
                            ),
                            child: Text(
                              _describeLogEntry(entry),
                              style: textTheme.bodySmall?.copyWith(height: 1.4),
                            ),
                          ),
                        ],
                        const SizedBox(height: AppSpacing.sm),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  String _describeLogEntry(Map<String, dynamic> entry) {
    final user = entry['create_user'];
    final userName = user is Map
        ? (user['display_name'] ?? user['name'] ?? '').toString()
        : (user ?? '').toString();
    final desc = (entry['description'] ??
            entry['content'] ??
            entry['display_name'] ??
            '')
        .toString()
        .trim();
    if (userName.isNotEmpty && desc.isNotEmpty) return '$userName：$desc';
    if (desc.isNotEmpty) return desc;
    return userName;
  }
}

class _PhaseRow extends StatelessWidget {
  const _PhaseRow({
    required this.phase,
    required this.isLast,
  });

  final EhallProcessPhase phase;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    final st = phase.state.toLowerCase();
    final isDone = st.contains('finish') ||
        st.contains('done') ||
        st.contains('pass') ||
        st == '2' ||
        st == 'completed';
    final isActive = st.contains('active') ||
        st.contains('running') ||
        st.contains('current') ||
        st == '1';
    final dotColor = isDone
        ? colors.success
        : (isActive ? colors.brandPrimary : colors.borderSubtle);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 12,
              height: 12,
              margin: const EdgeInsets.only(top: AppSpacing.xs),
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            if (!isLast)
              Container(
                width: 2,
                height: 28,
                color: isDone ? colors.success : colors.borderSubtle,
              ),
          ],
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              phase.displayName,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                color: isActive || isDone ? null : colors.textMuted,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
