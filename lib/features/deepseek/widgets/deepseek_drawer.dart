import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/deepseek_provider.dart';

enum _ConversationMenuAction { pin, rename, delete }

/// Gemini-inspired side drawer for conversation history.
class DeepSeekDrawer extends ConsumerStatefulWidget {
  const DeepSeekDrawer({
    super.key,
    required this.activeConversationId,
    required this.onSelectConversation,
    required this.onRenameConversation,
    required this.onTogglePinConversation,
    required this.onDeleteConversation,
    required this.onNewChat,
  });

  final String activeConversationId;
  final void Function(DeepSeekConversation conversation) onSelectConversation;
  final void Function(DeepSeekConversation conversation) onRenameConversation;
  final void Function(DeepSeekConversation conversation, bool isPinned)
      onTogglePinConversation;
  final void Function(DeepSeekConversation conversation) onDeleteConversation;
  final VoidCallback onNewChat;

  @override
  ConsumerState<DeepSeekDrawer> createState() => _DeepSeekDrawerState();
}

class _DeepSeekDrawerState extends ConsumerState<DeepSeekDrawer> {
  bool _isSearching = false;
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final scaffoldBg = theme.scaffoldBackgroundColor;
    final textTheme = theme.textTheme;
    final convsAsync = ref.watch(deepSeekConversationsProvider);
    final convPrefs = ref.watch(deepSeekConversationPrefsProvider);

    final activeRowBg =
        isDark ? const Color(0xFF2C2C2C) : const Color(0xFFEEEEEE);

    return Drawer(
      width: 304,
      backgroundColor: scaffoldBg,
      surfaceTintColor: Colors.transparent,
      child: SafeArea(
        child: Stack(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header: icon + title + search + back chevron
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xl,
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.sm,
                  ),
                  child: _isSearching
                      ? Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _searchController,
                                autofocus: true,
                                onChanged: (v) =>
                                    setState(() => _query = v.trim()),
                                decoration: const InputDecoration(
                                  hintText: '搜索对话',
                                  filled: false,
                                  fillColor: Colors.transparent,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  isDense: true,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: '关闭搜索',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _isSearching = false;
                                  _query = '';
                                });
                              },
                            ),
                          ],
                        )
                      : Row(
                          children: [
                            SvgPicture.asset(
                              'assets/images/deepseek_icon.svg',
                              width: 22,
                              height: 22,
                              colorFilter: const ColorFilter.mode(
                                AppPalette.deepseek,
                                BlendMode.srcIn,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                '湘农 LLM',
                                style: textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: '搜索对话',
                              icon: const Icon(Icons.search_rounded),
                              onPressed: () =>
                                  setState(() => _isSearching = true),
                            ),
                            IconButton(
                              tooltip: '收起',
                              icon: const Icon(Icons.chevron_left_rounded),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ],
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xl,
                    AppSpacing.md,
                    AppSpacing.xl,
                    AppSpacing.xs,
                  ),
                  child: Text(
                    '全部',
                    style: textTheme.bodyMedium?.copyWith(
                      color: cs.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Expanded(
                  child: convsAsync.when(
                    loading: () => const AppLoadingState(label: '正在加载对话...'),
                    error: (err, _) => AppErrorState(
                      message: '加载对话失败\n$err',
                      retryLabel: '重试',
                      onRetry: () =>
                          ref.invalidate(deepSeekConversationsProvider),
                    ),
                    data: (convs) {
                      final visible = convs
                          .where((c) => !convPrefs.hiddenIds.contains(c.id))
                          .where(
                            (c) =>
                                _query.isEmpty ||
                                c.name
                                    .toLowerCase()
                                    .contains(_query.toLowerCase()),
                          )
                          .toList(growable: false);

                      if (visible.isEmpty) {
                        return AppEmptyState(
                          icon: Icons.chat_bubble_outline_rounded,
                          title: _query.isEmpty ? '暂无历史对话' : '未找到匹配的对话',
                        );
                      }

                      // Sort pinned conversations to the top while preserving order.
                      final pinned = <DeepSeekConversation>[];
                      final normal = <DeepSeekConversation>[];
                      for (final conv in visible) {
                        if (convPrefs.isPinned(
                          conv.id,
                          remotePinned: conv.pinned,
                        )) {
                          pinned.add(conv);
                        } else {
                          normal.add(conv);
                        }
                      }
                      final ordered = [...pinned, ...normal];

                      return ListView.builder(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          0,
                          AppSpacing.md,
                          88,
                        ),
                        itemCount: ordered.length,
                        itemBuilder: (context, index) {
                          final conv = ordered[index];
                          final isSelected =
                              conv.id == widget.activeConversationId;
                          final isPinned = convPrefs.isPinned(
                            conv.id,
                            remotePinned: conv.pinned,
                          );

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: Material(
                              color: isSelected
                                  ? activeRowBg
                                  : Colors.transparent,
                              shape: const StadiumBorder(),
                              child: InkWell(
                                customBorder: const StadiumBorder(),
                                onTap: () {
                                  Navigator.of(context).pop();
                                  widget.onSelectConversation(conv);
                                },
                                child: SizedBox(
                                  height: 40,
                                  child: Padding(
                                    padding: const EdgeInsets.only(
                                      left: AppSpacing.md,
                                      right: AppSpacing.xs,
                                    ),
                                    child: Row(
                                      children: [
                                        if (isPinned) ...[
                                          Icon(
                                            Icons.push_pin_rounded,
                                            size: 14,
                                            color: cs.onSurfaceVariant,
                                          ),
                                          const SizedBox(width: 6),
                                        ],
                                        Expanded(
                                          child: Text(
                                            conv.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style:
                                                textTheme.bodyMedium?.copyWith(
                                              color: isSelected
                                                  ? cs.onSurface
                                                  : cs.onSurfaceVariant,
                                              fontWeight: isSelected
                                                  ? FontWeight.w500
                                                  : FontWeight.w400,
                                            ),
                                          ),
                                        ),
                                        PopupMenuButton<
                                            _ConversationMenuAction>(
                                          tooltip: '更多',
                                          padding: EdgeInsets.zero,
                                          iconSize: 18,
                                          icon: Icon(
                                            Icons.more_horiz_rounded,
                                            size: 18,
                                            color: cs.onSurfaceVariant,
                                          ),
                                          constraints: const BoxConstraints(
                                            minWidth: 120,
                                          ),
                                          onSelected: (action) {
                                            switch (action) {
                                              case _ConversationMenuAction.pin:
                                                widget.onTogglePinConversation(
                                                  conv,
                                                  isPinned,
                                                );
                                                break;
                                              case _ConversationMenuAction
                                                    .rename:
                                                widget
                                                    .onRenameConversation(conv);
                                                break;
                                              case _ConversationMenuAction
                                                    .delete:
                                                widget
                                                    .onDeleteConversation(conv);
                                                break;
                                            }
                                          },
                                          itemBuilder: (ctx) => [
                                            PopupMenuItem(
                                              value:
                                                  _ConversationMenuAction.pin,
                                              height: 40,
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    isPinned
                                                        ? Icons.push_pin_rounded
                                                        : Icons
                                                            .push_pin_outlined,
                                                    size: 18,
                                                    color: cs.onSurface,
                                                  ),
                                                  const SizedBox(
                                                      width: AppSpacing.sm),
                                                  Text(
                                                    isPinned ? '取消置顶' : '置顶',
                                                  ),
                                                ],
                                              ),
                                            ),
                                            PopupMenuItem(
                                              value: _ConversationMenuAction
                                                  .rename,
                                              height: 40,
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    Icons.edit_outlined,
                                                    size: 18,
                                                    color: cs.onSurface,
                                                  ),
                                                  const SizedBox(
                                                      width: AppSpacing.sm),
                                                  const Text('重命名'),
                                                ],
                                              ),
                                            ),
                                            PopupMenuItem(
                                              value: _ConversationMenuAction
                                                  .delete,
                                              height: 40,
                                              child: Row(
                                                children: [
                                                  Icon(
                                                    Icons
                                                        .delete_outline_rounded,
                                                    size: 18,
                                                    color: cs.error,
                                                  ),
                                                  const SizedBox(
                                                      width: AppSpacing.sm),
                                                  Text(
                                                    '删除',
                                                    style: TextStyle(
                                                      color: cs.error,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
            // Floating "New chat" pill button at bottom-right (matches Gemini)
            Positioned(
              right: AppSpacing.lg,
              bottom: AppSpacing.lg,
              child: FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onNewChat();
                },
                style: FilledButton.styleFrom(
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.md,
                  ),
                ),
                icon: const Icon(Icons.edit_outlined, size: 20),
                label: const Text('对话'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
