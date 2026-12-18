import 'dart:async';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/deepseek_provider.dart';

class _ChatTurn {
  _ChatTurn({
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

class DeepSeekScreen extends ConsumerStatefulWidget {
  const DeepSeekScreen({super.key});

  @override
  ConsumerState<DeepSeekScreen> createState() => _DeepSeekScreenState();
}

class _DeepSeekScreenState extends ConsumerState<DeepSeekScreen> {
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();

  final List<_ChatTurn> _turns = [];
  String _conversationId = '';
  String _conversationTitle = 'DeepSeek';
  String? _lastMessageId;
  bool _isStreaming = false;
  bool _isLoadingHistory = false;
  String? _historyError;
  StreamSubscription<DeepSeekStreamEvent>? _streamSub;

  @override
  void dispose() {
    _streamSub?.cancel();
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _startNewChat() {
    _streamSub?.cancel();
    setState(() {
      _turns.clear();
      _conversationId = '';
      _conversationTitle = 'DeepSeek';
      _lastMessageId = null;
      _isStreaming = false;
      _historyError = null;
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _sendPrompt([String? preset]) async {
    final text = (preset ?? _inputController.text).trim();
    if (text.isEmpty || _isStreaming) return;

    if (preset == null) {
      _inputController.clear();
    }

    final turn = _ChatTurn(
      id: 'pending-${DateTime.now().millisecondsSinceEpoch}',
      query: text,
      isStreaming: true,
    );

    final isNewConversation = _conversationId.isEmpty;

    setState(() {
      _turns.add(turn);
      _isStreaming = true;
      _historyError = null;
    });
    _scrollToBottom();

    try {
      final gateway = ref.read(deepSeekGatewayProvider);
      final stream = gateway.sendMessageStream(
        query: text,
        conversationId: _conversationId,
        parentMessageId: _lastMessageId,
      );

      final completer = Completer<void>();
      _streamSub = stream.listen(
        (event) {
          if (!mounted) return;
          setState(() {
            if (event.conversationId.isNotEmpty) {
              _conversationId = event.conversationId;
            }
            if (event.messageId.isNotEmpty) {
              turn.id = event.messageId;
              _lastMessageId = event.messageId;
            }
            if (event.type == DeepSeekStreamEventType.messageDelta) {
              turn.answer += event.answerDelta;
            } else if (event.type == DeepSeekStreamEventType.error) {
              turn.error = event.errorMessage ?? '对话请求失败';
            }
          });
          _scrollToBottom();
        },
        onError: (Object err) {
          if (!mounted) return;
          setState(() {
            turn.isStreaming = false;
            turn.error = '请求失败：$err';
            _isStreaming = false;
          });
          if (!completer.isCompleted) completer.complete();
        },
        onDone: () {
          if (!mounted) return;
          setState(() {
            turn.isStreaming = false;
            _isStreaming = false;
          });
          if (!completer.isCompleted) completer.complete();
        },
        cancelOnError: false,
      );

      await completer.future;

      if (isNewConversation && _conversationId.isNotEmpty) {
        final suggestedTitle =
            text.length > 18 ? '${text.substring(0, 18)}…' : text;
        if (mounted) {
          setState(() => _conversationTitle = suggestedTitle);
        }
        try {
          await gateway.renameConversation(
            conversationId: _conversationId,
            name: suggestedTitle,
          );
          ref.invalidate(deepSeekConversationsProvider);
        } catch (_) {}
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        turn.isStreaming = false;
        turn.error = '发送失败：$e';
        _isStreaming = false;
      });
    }
  }

  Future<void> _loadConversation(DeepSeekConversation conv) async {
    _streamSub?.cancel();
    setState(() {
      _isStreaming = false;
      _isLoadingHistory = true;
      _historyError = null;
      _conversationId = conv.id;
      _conversationTitle = conv.name;
      _turns.clear();
      _lastMessageId = null;
    });

    try {
      final messages = await ref.read(deepSeekGatewayProvider).listMessages(
            conversationId: conv.id,
            limit: 50,
          );
      if (!mounted) return;
      setState(() {
        for (final m in messages) {
          _turns.add(
            _ChatTurn(
              id: m.id,
              query: m.query,
              answer: m.answer,
              error: m.error,
            ),
          );
          _lastMessageId = m.id;
        }
        _isLoadingHistory = false;
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoadingHistory = false;
        _historyError = '加载历史消息失败：$e';
      });
    }
  }

  Future<void> _showRenameDialog(DeepSeekConversation conv) async {
    final controller = TextEditingController(text: conv.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('重命名对话'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: '输入新的对话标题',
            border: OutlineInputBorder(borderRadius: AppRadius.button),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (newName == null || newName.isEmpty) return;

    try {
      await ref.read(deepSeekGatewayProvider).renameConversation(
            conversationId: conv.id,
            name: newName,
          );
      if (_conversationId == conv.id && mounted) {
        setState(() => _conversationTitle = newName);
      }
      ref.invalidate(deepSeekConversationsProvider);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('重命名失败：$e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  void _showHistorySheet() {
    ref.invalidate(deepSeekConversationsProvider);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.85,
          builder: (_, scrollController) {
            return Consumer(
              builder: (context, ref, _) {
                final convsAsync = ref.watch(deepSeekConversationsProvider);
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.lg,
                        AppSpacing.sm,
                        AppSpacing.sm,
                      ),
                      child: Row(
                        children: [
                          Text(
                            '历史对话',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const Spacer(),
                          TextButton.icon(
                            onPressed: () {
                              Navigator.of(sheetContext).pop();
                              _startNewChat();
                            },
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('新对话'),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: convsAsync.when(
                        loading: () =>
                            const AppLoadingState(label: '正在加载会话列表...'),
                        error: (err, _) => AppErrorState(
                          message: '加载会话失败\n$err',
                          retryLabel: '重试',
                          onRetry: () =>
                              ref.invalidate(deepSeekConversationsProvider),
                        ),
                        data: (convs) {
                          if (convs.isEmpty) {
                            return const AppEmptyState(
                              icon: Icons.chat_bubble_outline_rounded,
                              title: '暂无历史对话',
                            );
                          }
                          return ListView.separated(
                            controller: scrollController,
                            itemCount: convs.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (_, index) {
                              final conv = convs[index];
                              final selected = conv.id == _conversationId;
                              return ListTile(
                                selected: selected,
                                leading: Icon(
                                  conv.pinned
                                      ? Icons.push_pin_rounded
                                      : Icons.chat_bubble_outline_rounded,
                                ),
                                title: Text(
                                  conv.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: IconButton(
                                  tooltip: '重命名',
                                  icon: const Icon(Icons.edit_outlined, size: 18),
                                  onPressed: () => _showRenameDialog(conv),
                                ),
                                onTap: () {
                                  Navigator.of(sheetContext).pop();
                                  _loadConversation(conv);
                                },
                              );
                            },
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  Future<void> _copyText(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('已复制到剪贴板'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final siteAsync = ref.watch(deepSeekSiteInfoProvider);
    final opening = siteAsync.valueOrNull?.openingStatement ??
        '我是湖南农业大学DeepSeek机器人，请问有什么可以帮您的吗？';
    final cs = Theme.of(context).colorScheme;

    return AppPageScaffold(
      title: _conversationTitle,
      actions: [
        IconButton(
          tooltip: '历史对话',
          icon: const Icon(Icons.history_rounded),
          onPressed: _showHistorySheet,
        ),
        IconButton(
          tooltip: '新对话',
          icon: const Icon(Icons.add_comment_outlined),
          onPressed: _startNewChat,
        ),
      ],
      body: Column(
        children: [
          Expanded(
            child: _isLoadingHistory
                ? const AppLoadingState(label: '正在加载历史消息...')
                : _historyError != null
                    ? AppErrorState(
                        message: _historyError!,
                        retryLabel: '重试',
                        onRetry: _startNewChat,
                      )
                    : _turns.isEmpty
                        ? _EmptyOpeningView(
                            openingStatement: opening,
                            onPromptTap: _sendPrompt,
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.all(AppSpacing.lg),
                            itemCount: _turns.length,
                            itemBuilder: (_, index) {
                              final turn = _turns[index];
                              return _TurnWidget(
                                turn: turn,
                                onCopy: _copyText,
                              );
                            },
                          ),
          ),
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              decoration: BoxDecoration(
                color: cs.surface,
                border: Border(
                  top: BorderSide(color: cs.outlineVariant, width: 0.5),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputController,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _sendPrompt(),
                      decoration: const InputDecoration(
                        hintText: '输入问题，默认直连校园网（失败自动切 WebVPN）',
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: AppRadius.button,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  FilledButton(
                    onPressed: _isStreaming ? null : () => _sendPrompt(),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 44),
                      padding: EdgeInsets.zero,
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppRadius.button,
                      ),
                    ),
                    child: _isStreaming
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: cs.onSurfaceVariant,
                            ),
                          )
                        : const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyOpeningView extends StatelessWidget {
  const _EmptyOpeningView({
    required this.openingStatement,
    required this.onPromptTap,
  });

  final String openingStatement;
  final void Function(String prompt) onPromptTap;

  static const _quickPrompts = [
    '帮我写一段请假说明',
    '图书馆开放时间是什么时候？',
    '帮我润色一段实验报告总结',
  ];

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.xl),
      children: [
        const SizedBox(height: AppSpacing.xl),
        Center(
          child: Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              borderRadius: AppRadius.card,
            ),
            child: Icon(
              Icons.auto_awesome_rounded,
              color: cs.onPrimaryContainer,
              size: 28,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          '湖南农业大学 DeepSeek',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          openingStatement,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: cs.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: _quickPrompts
              .map(
                (prompt) => ActionChip(
                  label: Text(prompt),
                  onPressed: () => onPromptTap(prompt),
                ),
              )
              .toList(growable: false),
        ),
      ],
    );
  }
}

class _TurnWidget extends StatelessWidget {
  const _TurnWidget({
    required this.turn,
    required this.onCopy,
  });

  final _ChatTurn turn;
  final Future<void> Function(String text) onCopy;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 300),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm,
              ),
              decoration: BoxDecoration(
                color: cs.primaryContainer,
                borderRadius: AppRadius.card,
              ),
              child: SelectableText(
                turn.query,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: cs.onPrimaryContainer,
                    ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (turn.answer.isNotEmpty)
                  MarkdownBody(
                    data: turn.answer,
                    selectable: true,
                  )
                else if (turn.isStreaming)
                  Row(
                    children: [
                      SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: cs.primary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        '正在思考...',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                if (turn.error != null) ...[
                  if (turn.answer.isNotEmpty)
                    const SizedBox(height: AppSpacing.sm),
                  Text(
                    turn.error!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.error,
                        ),
                  ),
                ],
                if (turn.answer.isNotEmpty && !turn.isStreaming) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Align(
                    alignment: Alignment.centerRight,
                    child: IconButton(
                      tooltip: '复制回答',
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.copy_rounded,
                        size: 16,
                        color: cs.onSurfaceVariant,
                      ),
                      onPressed: () => onCopy(turn.answer),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
