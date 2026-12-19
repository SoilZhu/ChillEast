import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/ehall_provider.dart';

/// 办件详情页（视觉与报修系统 `RepairDetailScreen` 对齐：平铺无边框卡片 + 状态角标 + 分隔线 + 流转时间线）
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

  String _formatDate(dynamic raw) {
    if (raw is num && raw > 0) {
      final dt = DateTime.fromMillisecondsSinceEpoch(raw.toInt());
      final m = dt.month.toString().padLeft(2, '0');
      final d = dt.day.toString().padLeft(2, '0');
      final h = dt.hour.toString().padLeft(2, '0');
      final min = dt.minute.toString().padLeft(2, '0');
      return '${dt.year}-$m-$d $h:$min';
    }
    return '';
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    final bgColor = theme.scaffoldBackgroundColor;
    final key = (
      orderId: orderId,
      orderType: orderType,
      processInstanceId: processInstanceId,
    );
    final detailAsync = ref.watch(ehallOrderDetailProvider(key));

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        surfaceTintColor: bgColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text('办件详情'),
        actions: [
          IconButton(
            tooltip: '刷新',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(ehallOrderDetailProvider(key)),
          ),
        ],
      ),
      body: detailAsync.when(
        loading: () => Center(
          child: CircularProgressIndicator(color: colors.brandPrimary),
        ),
        error: (err, _) => AppErrorState(
          message: '加载办件详情失败\n$err',
          retryLabel: '重试',
          onRetry: () => ref.invalidate(ehallOrderDetailProvider(key)),
        ),
        data: (detail) {
          final statusMap = detail.data['flow_status'];
          final statusName = statusMap is Map
              ? (statusMap['name'] ?? '').toString().toUpperCase()
              : '';
          final statusLabel = statusMap is Map
              ? (statusMap['display_name'] ?? statusName).toString().trim()
              : '';
          final isDone = statusName == 'CLOSED' || statusLabel.contains('完成');
          final isDraft = statusName == 'NEW' || statusLabel.contains('草稿');
          final statusColor = isDone
              ? colors.info
              : (isDraft ? colors.warning : colors.brandPrimary);

          final startTime = _formatDate(detail.data['start_time']);
          final closeTime = _formatDate(detail.data['close_time']);
          final nodeName = (detail.data['node_name'] ?? '').toString().trim();

          final visibleFields = detail.components
              .where(
                (c) =>
                    !c.hidden &&
                    c.editor != 'group' &&
                    c.editor != 'label' &&
                    c.label.isNotEmpty,
              )
              .map(
                (c) => (
                  label: c.label,
                  value: _formatFieldValue(detail.data[c.name]),
                ),
              )
              .where((entry) => entry.value.isNotEmpty)
              .toList(growable: false);

          return RefreshIndicator(
            color: colors.brandPrimary,
            onRefresh: () async {
              ref.invalidate(ehallOrderDetailProvider(key));
              await ref.read(ehallOrderDetailProvider(key).future);
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                AppSpacing.xxl,
              ),
              children: [
                // 1. 基本信息（与 RepairDetailScreen 对齐的无边框平铺头部）
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        detail.title.isNotEmpty ? detail.title : fallbackTitle,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    if (statusLabel.isNotEmpty) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xs,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.12),
                          borderRadius: const BorderRadius.all(
                            Radius.circular(AppRadius.sm),
                          ),
                        ),
                        child: Text(
                          statusLabel,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                if (detail.code.isNotEmpty)
                  _DetailRow(label: '工单编号', value: detail.code),
                if (nodeName.isNotEmpty)
                  _DetailRow(label: '当前节点', value: nodeName),
                if (startTime.isNotEmpty)
                  _DetailRow(label: '发起时间', value: startTime),
                if (closeTime.isNotEmpty)
                  _DetailRow(label: '办结时间', value: closeTime),

                // 2. 表单信息
                if (visibleFields.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Divider(height: 1, color: colors.borderSubtle),
                  const SizedBox(height: AppSpacing.lg),
                  const _SectionTitle(title: '申请内容'),
                  const SizedBox(height: AppSpacing.sm),
                  for (final f in visibleFields)
                    _DetailRow(label: f.label, value: f.value),
                ],

                // 3. 流程阶段
                if (detail.phases.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Divider(height: 1, color: colors.borderSubtle),
                  const SizedBox(height: AppSpacing.lg),
                  const _SectionTitle(title: '流程进度'),
                  const SizedBox(height: AppSpacing.sm),
                  for (var i = 0; i < detail.phases.length; i++)
                    _PhaseRow(
                      phase: detail.phases[i],
                      isLast: i == detail.phases.length - 1,
                    ),
                ],

                // 4. 流转历史记录
                if (detail.activeLogGroups.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  Divider(height: 1, color: colors.borderSubtle),
                  const SizedBox(height: AppSpacing.lg),
                  const _SectionTitle(title: '流转记录'),
                  const SizedBox(height: AppSpacing.sm),
                  for (final group in detail.activeLogGroups) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: Text(
                        group.date,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.brandPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    for (var i = 0; i < group.entries.length; i++)
                      _TimelineEntry(
                        text: _describeLogEntry(group.entries[i]),
                        isLast: i == group.entries.length - 1,
                      ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      title,
      style: theme.textTheme.titleSmall?.copyWith(
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.textMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(height: 1.4),
            ),
          ),
        ],
      ),
    );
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
              width: 10,
              height: 10,
              margin: const EdgeInsets.only(top: AppSpacing.xs),
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
            if (!isLast)
              Container(
                width: 1.5,
                height: 24,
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

class _TimelineEntry extends StatelessWidget {
  const _TimelineEntry({
    required this.text,
    required this.isLast,
  });

  final String text;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 8,
              height: 8,
              margin: const EdgeInsets.only(top: 6),
              decoration: BoxDecoration(
                color: colors.brandPrimary,
                shape: BoxShape.circle,
              ),
            ),
            if (!isLast)
              Container(
                width: 1.5,
                height: 22,
                color: colors.borderSubtle,
              ),
          ],
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              text,
              style: textTheme.bodySmall?.copyWith(height: 1.45),
            ),
          ),
        ),
      ],
    );
  }
}
