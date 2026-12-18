import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_tokens.dart';
import '../../../core/widgets/app_state_views.dart';
import '../providers/deepseek_provider.dart';

/// Gemini-inspired side drawer for DeepSeek conversation history.
///
/// Only includes entries backed by real functionality: search/filter history,
/// switch conversation, rename conversation, and start a new chat.
class DeepSeekDrawer extends ConsumerStatefulWidget {
  const DeepSeekDrawer({
    super.key,
    required this.activeConversationId,
    required this.onSelectConversation,
    required this.onRenameConversation,
    required this.onNewChat,
  });

  final String activeConversationId;
  final void Function(DeepSeekConversation conversation) onSelectConversation;
  final void Function(DeepSeekConversation conversation) onRenameConversation;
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
    final cs = Theme.of(context).colorScheme;
    final colors = context.appColors;
    final scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final textTheme = Theme.of(context).textTheme;
    final convsAsync = ref.watch(deepSeekConversationsProvider);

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
                // Header: title + search + close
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
                            Expanded(
                              child: Text(
                                '湘农 DeepSeek',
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
                              tooltip: '关闭',
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () => Navigator.of(context).pop(),
                            ),
                          ],
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xl,
                    AppSpacing.lg,
                    AppSpacing.xl,
                    AppSpacing.sm,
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
                      final filtered = _query.isEmpty
                          ? convs
                          : convs
                              .where(
                                (c) => c.name
                                    .toLowerCase()
                                    .contains(_query.toLowerCase()),
                              )
                              .toList(growable: false);

                      if (filtered.isEmpty) {
                        return AppEmptyState(
                          icon: Icons.chat_bubble_outline_rounded,
                          title: _query.isEmpty ? '暂无历史对话' : '未找到匹配的对话',
                        );
                      }

                      return ListView.builder(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          0,
                          AppSpacing.md,
                          88,
                        ),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final conv = filtered[index];
                          final isSelected =
                              conv.id == widget.activeConversationId;
                          return Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.xs,
                            ),
                            child: Material(
                              color: isSelected
                                  ? colors.surfaceElevated
                                  : Colors.transparent,
                              shape: StadiumBorder(
                                side: isSelected
                                    ? BorderSide(
                                        color: colors.borderSubtle,
                                        width: 0.6,
                                      )
                                    : BorderSide.none,
                              ),
                              child: InkWell(
                                customBorder: const StadiumBorder(),
                                onTap: () {
                                  Navigator.of(context).pop();
                                  widget.onSelectConversation(conv);
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.lg,
                                    vertical: AppSpacing.md,
                                  ),
                                  child: Row(
                                    children: [
                                      if (conv.pinned) ...[
                                        Icon(
                                          Icons.push_pin_rounded,
                                          size: 16,
                                          color: cs.onSurfaceVariant,
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                      ],
                                      Expanded(
                                        child: Text(
                                          conv.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.bodyLarge?.copyWith(
                                            color: isSelected
                                                ? cs.onSurface
                                                : cs.onSurfaceVariant,
                                            fontWeight: isSelected
                                                ? FontWeight.w500
                                                : FontWeight.w400,
                                          ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: '重命名',
                                        visualDensity: VisualDensity.compact,
                                        padding: EdgeInsets.zero,
                                        constraints: const BoxConstraints(
                                          minWidth: 32,
                                          minHeight: 32,
                                        ),
                                        icon: Icon(
                                          Icons.edit_outlined,
                                          size: 18,
                                          color: cs.onSurfaceVariant,
                                        ),
                                        onPressed: () =>
                                            widget.onRenameConversation(conv),
                                      ),
                                    ],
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
