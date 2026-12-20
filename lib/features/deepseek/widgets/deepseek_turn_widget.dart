import 'package:flutter/material.dart';

import '../../../core/theme/app_tokens.dart';
import 'deepseek_markdown.dart';

/// Single query/response turn displayed in the DeepSeek conversation view.
class DeepSeekChatTurn {
  DeepSeekChatTurn({
    required this.id,
    required this.query,
    this.answer = '',
    this.isStreaming = false,
    this.error,
  });

  String id;
  final String query;
  String answer;
  bool isStreaming;
  String? error;
}

/// Renders one user prompt bubble and its borderless assistant response.
class DeepSeekTurnWidget extends StatelessWidget {
  const DeepSeekTurnWidget({
    super.key,
    required this.turn,
    required this.isLast,
    required this.onCopy,
    this.onRegenerate,
  });

  final DeepSeekChatTurn turn;
  final bool isLast;
  final Future<void> Function(String text) onCopy;
  final VoidCallback? onRegenerate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final textTheme = theme.textTheme;
    final bubbleColor = cs.surfaceContainerHighest;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: bubbleColor,
                borderRadius: BorderRadius.circular(AppRadius.bubble),
              ),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 280),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: 10,
                ),
                child: SelectableText(
                  turn.query,
                  style: textTheme.bodyLarge?.copyWith(
                    color: cs.onSurface,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          if (turn.answer.isNotEmpty)
            DeepSeekMarkdownBody(data: turn.answer)
          else if (turn.isStreaming)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
                child: Icon(
                  Icons.more_horiz_rounded,
                  size: 28,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ),
          if (turn.error != null) ...[
            if (turn.answer.isNotEmpty) const SizedBox(height: AppSpacing.sm),
            Text(
              turn.error!,
              style: textTheme.bodySmall?.copyWith(color: cs.error),
            ),
          ],
          if (!turn.isStreaming && turn.answer.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                if (onRegenerate != null)
                  IconButton(
                    tooltip: '重新生成',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.refresh_rounded,
                      size: 18,
                      color: cs.onSurfaceVariant,
                    ),
                    onPressed: onRegenerate,
                  ),
                IconButton(
                  tooltip: '复制回答',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    Icons.copy_rounded,
                    size: 18,
                    color: cs.onSurfaceVariant,
                  ),
                  onPressed: () => onCopy(turn.answer),
                ),
              ],
            ),
            if (isLast) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                '湘农 LLM 是一款 AI 工具，其回答未必正确无误。',
                style: textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
