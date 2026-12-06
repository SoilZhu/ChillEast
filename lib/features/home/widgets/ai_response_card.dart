import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/ai/ai_provider.dart';
import '../../../core/utils/l10n_extension.dart';
import 'ai_message_item.dart';
import 'ai_quick_prompts.dart';

export 'ai_quick_prompts.dart' show AiQuickPromptsList;

/// 贴合 MD2 规范的 AI 响应卡片组件
class AiResponseCard extends ConsumerStatefulWidget {
  final VoidCallback? onClose;
  final ValueChanged<String>? onQuickQuerySelected;

  const AiResponseCard({
    super.key,
    this.onClose,
    this.onQuickQuerySelected,
  });

  @override
  ConsumerState<AiResponseCard> createState() => _AiResponseCardState();
}

class _AiResponseCardState extends ConsumerState<AiResponseCard> {
  final ScrollController _scrollController = ScrollController();
  GlobalKey _latestUserMessageKey = GlobalKey();
  int _lastUserMessageCount = 0;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToLatestUserMessage() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final targetContext = _latestUserMessageKey.currentContext;
      if (targetContext != null && targetContext.mounted) {
        Scrollable.ensureVisible(
          targetContext,
          alignment: 0.0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      } else if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final aiState = ref.watch(aiAssistantProvider);

    final userMessageCount =
        aiState.displayMessages.where((m) => m.role == 'user').length;
    if (userMessageCount != _lastUserMessageCount) {
      _lastUserMessageCount = userMessageCount;
      _latestUserMessageKey = GlobalKey();
    }

    ref.listen<AiAssistantState>(aiAssistantProvider, (prev, next) {
      if (next.displayMessages.length != prev?.displayMessages.length ||
          next.isLoading != prev?.isLoading) {
        _scrollToLatestUserMessage();
      }
    });

    final screenHeight = MediaQuery.of(context).size.height;
    final cardMaxHeight = screenHeight * 0.52;

    return Material(
      type: MaterialType.transparency,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: Container(
          width: double.infinity,
          constraints: BoxConstraints(
            maxHeight: cardMaxHeight,
            minHeight: 100,
          ),
          margin: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
            borderRadius: BorderRadius.circular(8),
            boxShadow: [
              BoxShadow(
                color: isDark
                    ? Colors.black.withValues(alpha: 0.5)
                    : Colors.black.withValues(alpha: 0.18),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.12)
                  : Colors.grey.withValues(alpha: 0.1),
              width: 1.0,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildCardHeader(context, aiState, isDark),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                    child: _buildCardContent(context, aiState, isDark),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 卡片头部（显示记忆入口、新对话与配置）
  Widget _buildCardHeader(
      BuildContext context, AiAssistantState aiState, bool isDark) {
    if (aiState.displayMessages.isEmpty) {
      return const SizedBox(height: 6);
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 2),
      decoration: const BoxDecoration(color: Colors.transparent),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          GestureDetector(
            onTap: () => context.push('/ai_memory'),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.psychology_outlined,
                    size: 14,
                    color: isDark ? Colors.white60 : Colors.grey[600],
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '记忆',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: isDark ? Colors.white60 : Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => ref.read(aiAssistantProvider.notifier).clearSession(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Row(
                children: [
                  Icon(
                    Icons.refresh_rounded,
                    size: 14,
                    color: isDark ? Colors.white60 : Colors.grey[500],
                  ),
                  const SizedBox(width: 3),
                  Text(
                    context.l10n.newChat,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: isDark ? Colors.white60 : Colors.grey[500],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () => context.push('/ai_settings'),
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: Icon(
                Icons.code_rounded,
                size: 16,
                color: isDark ? Colors.white60 : Colors.grey[500],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 卡片主体
  Widget _buildCardContent(
      BuildContext context, AiAssistantState aiState, bool isDark) {
    if (aiState.errorMessage != null && aiState.displayMessages.isEmpty) {
      return _buildErrorState(context, aiState.errorMessage!);
    }

    if (aiState.displayMessages.isEmpty && !aiState.isLoading) {
      return AiQuickPromptsPanel(isDark: isDark);
    }

    final isLimitReached = aiState.isRoundLimitReached;
    final hasError =
        aiState.errorMessage != null && !aiState.isLoading && !isLimitReached;
    final itemCount = aiState.displayMessages.length +
        (aiState.isLoading ? 1 : 0) +
        (hasError ? 1 : 0) +
        (isLimitReached ? 1 : 0);

    final latestUserMessageIndex =
        aiState.displayMessages.lastIndexWhere((m) => m.role == 'user');

    return ListView.builder(
      controller: _scrollController,
      shrinkWrap: true,
      physics: const BouncingScrollPhysics(),
      itemCount: itemCount,
      itemBuilder: (context, index) {
        if (index < aiState.displayMessages.length) {
          final msg = aiState.displayMessages[index];
          final isLatestUser = index == latestUserMessageIndex;
          return AiMessageItem(
            key: isLatestUser ? _latestUserMessageKey : null,
            msg: msg,
            isDark: isDark,
          );
        }
        var nextIdx = index - aiState.displayMessages.length;
        if (aiState.isLoading) {
          if (nextIdx == 0) return AiThinkingBubble(isDark: isDark);
          nextIdx--;
        }
        if (hasError) {
          if (nextIdx == 0) {
            return AiErrorMessageBubble(
              error: aiState.errorMessage!,
              isDark: isDark,
            );
          }
          nextIdx--;
        }
        if (isLimitReached && nextIdx == 0) {
          return AiRoundLimitBanner(
            isDark: isDark,
            onNewSession: () =>
                ref.read(aiAssistantProvider.notifier).clearSession(),
          );
        }
        return const SizedBox.shrink();
      },
    );
  }

  Widget _buildErrorState(BuildContext context, String error) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded,
              size: 32, color: Colors.redAccent),
          const SizedBox(height: 8),
          Text(
            error,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Colors.redAccent),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: () => context.push('/ai_settings'),
            icon: const Icon(Icons.code_rounded, size: 16),
            label: Text(context.l10n.checkAgentSettings),
          ),
        ],
      ),
    );
  }
}
