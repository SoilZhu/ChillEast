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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.redAccent.withValues(alpha: isDark ? 0.2 : 0.08),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: Colors.redAccent.withValues(alpha: isDark ? 0.4 : 0.3),
              width: 0.8,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 14,
                    color: Colors.redAccent,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    context.l10n.requestException,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.redAccent,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              SelectableText(
                error,
                style: TextStyle(
                  fontSize: 12.5,
                  color: isDark ? Colors.white : const Color(0xFF202124),
                ),
              ),
              const SizedBox(height: 6),
              GestureDetector(
                onTap: () => context.push('/ai_settings'),
                child: Text(
                  context.l10n.checkAgentSettingsArrow,
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF09C489),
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
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.orangeAccent.withValues(alpha: 0.12)
            : const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark
              ? Colors.orangeAccent.withValues(alpha: 0.3)
              : Colors.orangeAccent.withValues(alpha: 0.4),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 15,
                color: Colors.orangeAccent,
              ),
              const SizedBox(width: 6),
              Text(
                '已达本轮对话上限（20 轮）',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color:
                      isDark ? Colors.orangeAccent : const Color(0xFFE65100),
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
              color: isDark ? Colors.white70 : Colors.black87,
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: InkWell(
              onTap: onNewSession,
              borderRadius: BorderRadius.circular(4),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF09C489),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  '开启新对话',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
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
