import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/ehall_provider.dart';
import 'ehall_dynamic_form_screen.dart';

class EhallServiceDetailScreen extends ConsumerWidget {
  const EhallServiceDetailScreen({
    super.key,
    required this.serviceId,
    this.initialService,
  });

  final String serviceId;
  final EhallServiceItem? initialService;

  void _openWebUrl(BuildContext context, String title, String url) {
    context.push(
      '/webview',
      extra: {
        'title': title,
        'url': url,
        'userAgent': AppConstants.ehallUA,
        'showWebBack': true,
        'showAppBar': true,
      },
    );
  }

  void _handleApply(BuildContext context, EhallServiceItem service) {
    if (service.id == EhallGatewayImpl.emailApplyCatalogId) {
      context.push('/email_apply');
      return;
    }
    if (service.id == EhallGatewayImpl.undergraduateLeaveCatalogId) {
      context.push('/leave');
      return;
    }
    if (service.isExternalLink) {
      final url = service.externalUrl.isNotEmpty
          ? service.externalUrl
          : AppConstants.ehallUrl;
      _openWebUrl(context, service.displayName, url);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EhallDynamicFormScreen(
          serviceCatalogId: service.id,
          title: service.displayName,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.appColors;
    final cs = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final detailAsync = ref.watch(ehallServiceDetailProvider(serviceId));

    return Scaffold(
      appBar: AppBar(
        title: Text(initialService?.displayName ?? '服务详情'),
        actions: [
          IconButton(
            tooltip: '网页版办理',
            icon: const Icon(Icons.open_in_browser_rounded),
            onPressed: () => _openWebUrl(
              context,
              initialService?.displayName ?? '办事大厅',
              initialService?.externalUrl.isNotEmpty == true
                  ? initialService!.externalUrl
                  : AppConstants.ehallUrl,
            ),
          ),
        ],
      ),
      body: detailAsync.when(
        loading: () => const AppLoadingState(label: '正在加载服务详情...'),
        error: (err, _) => AppErrorState(
          message: '加载服务详情失败\n$err',
          retryLabel: '重试',
          onRetry: () => ref.invalidate(ehallServiceDetailProvider(serviceId)),
        ),
        data: (detail) {
          final s = detail.service;
          final isEmail = s.id == EhallGatewayImpl.emailApplyCatalogId;
          final isLeave = s.id == EhallGatewayImpl.undergraduateLeaveCatalogId;
          final actionLabel = isEmail
              ? '打开校园邮箱申请'
              : (isLeave
                  ? '在请假小程序中办理'
                  : (s.isExternalLink ? '跳转外部系统办理' : '我要办理'));

          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  children: [
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.displayName,
                            style: textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (s.description.isNotEmpty) ...[
                            const SizedBox(height: AppSpacing.sm),
                            Text(
                              s.description,
                              style: textTheme.bodyMedium?.copyWith(
                                color: colors.textMuted,
                                height: 1.5,
                              ),
                            ),
                          ],
                          const SizedBox(height: AppSpacing.md),
                          Wrap(
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.xs,
                            children: [
                              if (s.serviceForm.isNotEmpty)
                                Chip(label: Text(s.serviceForm)),
                              Chip(
                                label: Text(
                                  detail.hasPermission ? '可办理' : '暂无权限',
                                ),
                              ),
                              if (s.processingTime.isNotEmpty)
                                Chip(label: Text('时限：${s.processingTime}天')),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    const AppSectionHeader(title: '办事信息'),
                    const SizedBox(height: AppSpacing.sm),
                    AppCard(
                      child: Column(
                        children: [
                          if (s.departmentName.isNotEmpty)
                            _InfoRow(label: '主办部门', value: s.departmentName),
                          if (s.placeOfAcceptance.isNotEmpty)
                            _InfoRow(label: '办理地点', value: s.placeOfAcceptance),
                          if (s.openingTime.isNotEmpty)
                            _InfoRow(label: '受理时间', value: s.openingTime),
                          if (s.telephoneConsultation.isNotEmpty)
                            _InfoRow(
                              label: '咨询电话',
                              value: s.telephoneConsultation,
                            ),
                          if (s.departmentName.isEmpty &&
                              s.placeOfAcceptance.isEmpty &&
                              s.openingTime.isEmpty &&
                              s.telephoneConsultation.isEmpty)
                            Text(
                              '暂无额外办事说明',
                              style: textTheme.bodySmall?.copyWith(
                                color: colors.textMuted,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (s.attention.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.lg),
                      const AppSectionHeader(title: '注意事项'),
                      const SizedBox(height: AppSpacing.sm),
                      AppCard(
                        child: Text(
                          s.attention,
                          style: textTheme.bodyMedium?.copyWith(height: 1.5),
                        ),
                      ),
                    ],
                    if (detail.additionalLinks.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.lg),
                      const AppSectionHeader(title: '相关链接'),
                      const SizedBox(height: AppSpacing.sm),
                      for (final link in detail.additionalLinks) ...[
                        AppCard(
                          onTap: () => _openWebUrl(context, link.title, link.url),
                          child: Row(
                            children: [
                              Icon(
                                Icons.link_rounded,
                                color: colors.brandPrimary,
                              ),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(
                                child: Text(
                                  link.title,
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: colors.textMuted,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                    ],
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: detail.hasPermission || isEmail || isLeave
                          ? () => _handleApply(context, s)
                          : null,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        backgroundColor: colors.brandPrimary,
                        foregroundColor: cs.onPrimary,
                        shape: const RoundedRectangleBorder(
                          borderRadius: AppRadius.button,
                        ),
                      ),
                      child: Text(actionLabel),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
            ),
          ),
          Expanded(
            child: Text(value, style: textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}
