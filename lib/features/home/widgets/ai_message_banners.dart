part of 'ai_message_item.dart';

/// 错误提示气泡
class AiErrorMessageBubble extends StatelessWidget {
  final String error;
  final bool isDark;

  const AiErrorMessageBubble({
    super.key,
    required this.error,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final onSurface = Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: colors.danger.withValues(alpha: isDark ? 0.2 : 0.08),
            borderRadius: AppRadius.card,
            border: Border.all(
              color: colors.danger.withValues(alpha: isDark ? 0.4 : 0.3),
              width: 0.8,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 14,
                    color: colors.danger,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    context.l10n.requestException,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: colors.danger,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              SelectableText(
                error,
                style: TextStyle(
                  fontSize: 12.5,
                  color: onSurface,
                ),
              ),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () => context.push('/ai_settings'),
                child: Text(
                  context.l10n.checkAgentSettingsArrow,
                  style: TextStyle(
                    fontSize: 11,
                    color: colors.brandPrimary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 对话轮次达到上限提示横幅
class AiRoundLimitBanner extends StatelessWidget {
  final bool isDark;
  final VoidCallback onNewSession;

  const AiRoundLimitBanner({
    super.key,
    required this.isDark,
    required this.onNewSession,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.warning.withValues(alpha: isDark ? 0.12 : 0.1),
        borderRadius: AppRadius.card,
        border: Border.all(
          color: colors.warning.withValues(alpha: isDark ? 0.3 : 0.4),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.info_outline_rounded,
                size: 15,
                color: colors.warning,
              ),
              const SizedBox(width: 6),
              Text(
                '已达本轮对话上限（20 轮）',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: colors.warning,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '为了保证回答质量，每次对话最多支持 20 个来回。关键信息与偏好已沉淀至长期记忆，开启新对话即可继续交流。',
            style: TextStyle(
              fontSize: 11.5,
              height: 1.4,
              color: colorScheme.onSurface.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              onTap: onNewSession,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: colors.brandPrimary,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(
                  '开启新对话',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onPrimary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
