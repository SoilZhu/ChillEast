import 'dart:async';
import 'dart:math';

import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/platform/local_file_image.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/deepseek_provider.dart';
import '../widgets/deepseek_drawer.dart';
import '../widgets/deepseek_markdown.dart';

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
  static const List<String> _homeGreetings = [
    '哪一阵风把你吹来了？',
    '咳，别来无恙。',
    '有什么新鲜事？',
    '万事俱备，只欠东风。',
    '坐和放宽。',
    '剑阁峥嵘而崔嵬，一夫当关，万夫莫开。',
  ];

  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _inputController = TextEditingController();
  final _scrollController = ScrollController();
  final _random = Random();

  final List<_ChatTurn> _turns = [];
  String _conversationId = '';
  late String _greeting;
  String? _lastMessageId;
  String? _currentTaskId;
  bool _isStreaming = false;
  bool _isLoadingHistory = false;
  String? _historyError;
  StreamSubscription<DeepSeekStreamEvent>? _streamSub;
  Completer<void>? _activeStreamCompleter;

  @override
  void initState() {
    super.initState();
    _greeting = _pickGreeting();
    _inputController.addListener(_onInputChanged);
  }

  String _pickGreeting() =>
      _homeGreetings[_random.nextInt(_homeGreetings.length)];

  void _onInputChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _streamSub?.cancel();
    _inputController.removeListener(_onInputChanged);
    _inputController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _startNewChat() {
    _streamSub?.cancel();
    _streamSub = null;
    if (_activeStreamCompleter != null &&
        !_activeStreamCompleter!.isCompleted) {
      _activeStreamCompleter!.complete();
    }
    _activeStreamCompleter = null;
    setState(() {
      _turns.clear();
      _conversationId = '';
      _greeting = _pickGreeting();
      _lastMessageId = null;
      _currentTaskId = null;
      _isStreaming = false;
      _historyError = null;
    });
  }

  Future<void> _stopStreaming() async {
    final taskId = _currentTaskId;
    await _streamSub?.cancel();
    _streamSub = null;
    if (_activeStreamCompleter != null &&
        !_activeStreamCompleter!.isCompleted) {
      _activeStreamCompleter!.complete();
    }
    _activeStreamCompleter = null;
    if (mounted) {
      setState(() {
        _isStreaming = false;
        _currentTaskId = null;
        if (_turns.isNotEmpty) {
          _turns.last.isStreaming = false;
        }
      });
    }
    if (taskId != null && taskId.isNotEmpty) {
      try {
        await ref.read(deepSeekGatewayProvider).stopMessage(taskId: taskId);
      } catch (_) {}
    }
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
      _activeStreamCompleter = completer;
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
            if (event.taskId.isNotEmpty) {
              _currentTaskId = event.taskId;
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
            _currentTaskId = null;
          });
          if (!completer.isCompleted) completer.complete();
        },
        onDone: () {
          if (!mounted) return;
          setState(() {
            turn.isStreaming = false;
            _isStreaming = false;
            _currentTaskId = null;
          });
          if (!completer.isCompleted) completer.complete();
        },
        cancelOnError: false,
      );

      await completer.future;
      if (identical(_activeStreamCompleter, completer)) {
        _activeStreamCompleter = null;
      }

      if (isNewConversation && _conversationId.isNotEmpty) {
        final suggestedTitle =
            text.length > 18 ? '${text.substring(0, 18)}…' : text;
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

  Future<void> _togglePinConversation(
    DeepSeekConversation conv,
    bool isCurrentlyPinned,
  ) async {
    await ref
        .read(deepSeekConversationPrefsProvider.notifier)
        .setPinned(conv.id, !isCurrentlyPinned);
  }

  Future<void> _confirmDeleteConversation(DeepSeekConversation conv) async {
    final cs = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除对话'),
        content: Text('确定删除「${conv.name}」吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: cs.error,
              foregroundColor: cs.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    await ref
        .read(deepSeekConversationPrefsProvider.notifier)
        .hideConversation(conv.id);
    if (_conversationId == conv.id && mounted) {
      _startNewChat();
    }
  }

  void _openDrawer() {
    ref.invalidate(deepSeekConversationsProvider);
    _scaffoldKey.currentState?.openDrawer();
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

  ImageProvider? _getAvatarImage(AuthState authState) {
    final avatarUrl = authState.avatarUrl;
    if (authState.status == AuthStatus.unauthenticated || avatarUrl == null) {
      return null;
    }
    if (avatarUrl.startsWith('http') || avatarUrl.startsWith('data:')) {
      return NetworkImage(avatarUrl);
    }
    return localFileImageProvider(avatarUrl);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final colors = context.appColors;
    final isDark = theme.brightness == Brightness.dark;
    final scaffoldBg = theme.scaffoldBackgroundColor;
    final hasInput = _inputController.text.trim().isNotEmpty;
    final isHome =
        _turns.isEmpty && !_isLoadingHistory && _historyError == null;
    final authState = ref.watch(authStateProvider);
    final avatarImage = _getAvatarImage(authState);
    final gradientHeight = MediaQuery.sizeOf(context).height / 6;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: scaffoldBg,
      extendBodyBehindAppBar: true,
      drawer: DeepSeekDrawer(
        activeConversationId: _conversationId,
        onSelectConversation: _loadConversation,
        onRenameConversation: _showRenameDialog,
        onTogglePinConversation: _togglePinConversation,
        onDeleteConversation: _confirmDeleteConversation,
        onNewChat: _startNewChat,
      ),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        leadingWidth: 72,
        leading: Padding(
          padding: const EdgeInsets.only(left: AppSpacing.md),
          child: Center(
            child: Material(
              color: colors.surfaceElevated,
              shape: CircleBorder(
                side: BorderSide(color: colors.borderSubtle, width: 0.6),
              ),
              child: SizedBox(
                width: 40,
                height: 40,
                child: IconButton(
                  tooltip: '历史对话',
                  padding: EdgeInsets.zero,
                  icon: const Icon(Icons.drag_handle_rounded, size: 20),
                  onPressed: _openDrawer,
                ),
              ),
            ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.lg),
            child: Center(
              child: isHome
                  ? Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: colors.surfaceElevated,
                            border: Border.all(
                              color: colors.borderSubtle,
                              width: 0.6,
                            ),
                          ),
                          child: CircleAvatar(
                            radius: 19,
                            backgroundColor: isDark
                                ? const Color(0xFF2C2C2C)
                                : const Color(0xFFEEEEEE),
                            backgroundImage: avatarImage,
                            child: avatarImage == null
                                ? Icon(
                                    Icons.person_rounded,
                                    size: 20,
                                    color: cs.onSurfaceVariant,
                                  )
                                : null,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Material(
                          color: colors.surfaceElevated,
                          shape: CircleBorder(
                            side: BorderSide(
                              color: colors.borderSubtle,
                              width: 0.6,
                            ),
                          ),
                          child: SizedBox(
                            width: 40,
                            height: 40,
                            child: IconButton(
                              tooltip: '关闭',
                              padding: EdgeInsets.zero,
                              icon: const Icon(Icons.close_rounded, size: 20),
                              onPressed: () => Navigator.of(context).maybePop(),
                            ),
                          ),
                        ),
                      ],
                    )
                  : Material(
                      color: colors.surfaceElevated,
                      shape: StadiumBorder(
                        side: BorderSide(color: colors.borderSubtle, width: 0.6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: '新对话',
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 40,
                              minHeight: 40,
                            ),
                            icon: const Icon(Icons.edit_outlined, size: 20),
                            onPressed: _startNewChat,
                          ),
                          IconButton(
                            tooltip: '关闭',
                            visualDensity: VisualDensity.compact,
                            constraints: const BoxConstraints(
                              minWidth: 40,
                              minHeight: 40,
                            ),
                            icon: const Icon(Icons.close_rounded, size: 20),
                            onPressed: () => Navigator.of(context).maybePop(),
                          ),
                        ],
                      ),
                    ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          // Top 1/6 light-green -> transparent backdrop (includes status bar).
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: gradientHeight,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      colors.brandPrimary.withValues(alpha: isDark ? 0.16 : 0.18),
                      colors.brandPrimary.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            top: true,
            bottom: true,
            child: Column(
              children: [
                const SizedBox(height: kToolbarHeight),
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
                              ? Align(
                                  alignment: Alignment.centerLeft,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: AppSpacing.xl,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        SvgPicture.asset(
                                          'assets/images/deepseek_icon.svg',
                                          width: 36,
                                          height: 36,
                                          colorFilter: const ColorFilter.mode(
                                            AppPalette.deepseek,
                                            BlendMode.srcIn,
                                          ),
                                        ),
                                        const SizedBox(height: AppSpacing.md),
                                        Text(
                                          _greeting,
                                          style: theme.textTheme.headlineSmall
                                              ?.copyWith(
                                            fontWeight: FontWeight.w500,
                                            color: cs.onSurface,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                )
                              : ListView.builder(
                                  controller: _scrollController,
                                  padding: const EdgeInsets.fromLTRB(
                                    AppSpacing.lg,
                                    AppSpacing.md,
                                    AppSpacing.lg,
                                    AppSpacing.xl,
                                  ),
                                  itemCount: _turns.length,
                                  itemBuilder: (_, index) {
                                    final turn = _turns[index];
                                    final isLast = index == _turns.length - 1;
                                    return _GeminiTurnWidget(
                                      turn: turn,
                                      isLast: isLast,
                                      onCopy: _copyText,
                                      onRegenerate: _isStreaming
                                          ? null
                                          : () => _sendPrompt(turn.query),
                                    );
                                  },
                                ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.xs,
                    AppSpacing.lg,
                    AppSpacing.md,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.40 : 0.10,
                          ),
                          blurRadius: isDark ? 18 : 16,
                          spreadRadius: 0,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Material(
                      color: colors.surfaceElevated,
                      shape: StadiumBorder(
                        side: BorderSide(
                          color: colors.borderSubtle,
                          width: 0.6,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.xl,
                          AppSpacing.xs,
                          AppSpacing.sm,
                          AppSpacing.xs,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _inputController,
                                minLines: 1,
                                maxLines: 4,
                                keyboardType: TextInputType.multiline,
                                textInputAction: TextInputAction.newline,
                                decoration: const InputDecoration(
                                  hintText: '问问 湘农 LLM',
                                  filled: false,
                                  fillColor: Colors.transparent,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            if (_isStreaming)
                              IconButton.filledTonal(
                                tooltip: '停止生成',
                                onPressed: _stopStreaming,
                                style: IconButton.styleFrom(
                                  backgroundColor: colors.surfaceSubtle,
                                  foregroundColor: cs.onSurface,
                                ),
                                icon: const Icon(Icons.stop_rounded, size: 20),
                              )
                            else
                              IconButton.filled(
                                tooltip: '发送',
                                onPressed: hasInput ? () => _sendPrompt() : null,
                                style: IconButton.styleFrom(
                                  backgroundColor: cs.primary,
                                  foregroundColor: cs.onPrimary,
                                  disabledBackgroundColor: colors.surfaceSubtle,
                                  disabledForegroundColor: colors.textMuted,
                                ),
                                icon: const Icon(
                                  Icons.arrow_upward_rounded,
                                  size: 20,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GeminiTurnWidget extends StatelessWidget {
  const _GeminiTurnWidget({
    required this.turn,
    required this.isLast,
    required this.onCopy,
    this.onRegenerate,
  });

  final _ChatTurn turn;
  final bool isLast;
  final Future<void> Function(String text) onCopy;
  final VoidCallback? onRegenerate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final textTheme = theme.textTheme;
    final bubbleColor =
        isDark ? const Color(0xFF2C2C2C) : const Color(0xFFEEEEEE);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xl),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Right-aligned pure-gray rounded-rectangle user bubble
          // (pill-shaped when single line).
          Align(
            alignment: Alignment.centerRight,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: bubbleColor,
                borderRadius: BorderRadius.circular(24),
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
          // Borderless assistant response directly on canvas (matches Gemini)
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
