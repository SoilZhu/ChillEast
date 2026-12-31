import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/router/app_navigator.dart';
import '../models/notice_sender_group.dart';
import '../providers/notice_provider.dart'; // ✅ 导入新 Provider
import '../widgets/notice_sender_avatar.dart';
import 'notice_sender_screen.dart';
import '../../../core/state/auth_state.dart';
import '../../../core/widgets/login_required_placeholder.dart';
import '../../../core/utils/l10n_extension.dart';

class NoticeListScreen extends ConsumerStatefulWidget {
  const NoticeListScreen({super.key});

  @override
  ConsumerState<NoticeListScreen> createState() => _NoticeListScreenState();
}

class _NoticeListScreenState extends ConsumerState<NoticeListScreen> with AutomaticKeepAliveClientMixin {
  final ScrollController _scrollController = ScrollController();
  
  @override
  bool get wantKeepAlive => true; // ✅ 保持页面状态，切换 Tab 不会销毁
  
  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    Future.microtask(() {
      if (!mounted) return;
      final authState = ref.read(authStateProvider);
      final noticeState = ref.read(noticeProvider);
      if (authState.status == AuthStatus.authenticated &&
          !noticeState.hasLoaded &&
          !noticeState.isLoading &&
          noticeState.errorMessage == null) {
        ref.read(noticeProvider.notifier).refresh();
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      final noticeState = ref.read(noticeProvider);
      if (!noticeState.isLoading && !noticeState.isLoadingMore && noticeState.hasMore) {
        ref.read(noticeProvider.notifier).loadMore();
      }
    }
  }
  
  @override
  Widget build(BuildContext context) {
    super.build(context); // 必须调用 super.build
    final authState = ref.watch(authStateProvider);
    final noticeState = ref.watch(noticeProvider);
    
    return LayoutBuilder(
      builder: (context, constraints) {
        final isLargeScreen = constraints.maxWidth >= 600;
        return Scaffold(
          body: _buildBody(authState, noticeState, isLargeScreen: isLargeScreen),
        );
      },
    );
  }
  
  Widget _buildBody(AuthState authState, NoticeState noticeState, {required bool isLargeScreen}) {
    // 只有在完全没有本地账号信息时，才显示登录占位符
    if (authState.status == AuthStatus.unauthenticated && !authState.hasAccount) {
      return LoginRequiredPlaceholder(
        title: context.l10n.noticeLoginTitle,
        message: context.l10n.noticeLoginMessage,
        icon: Icons.notifications_paused_outlined,
      );
    }
    
    if ((noticeState.isLoading ||
            authState.status == AuthStatus.authenticating) &&
        noticeState.messages.isEmpty &&
        noticeState.errorMessage == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(context.l10n.loadingNotices),
          ],
        ),
      );
    }
    
    if (noticeState.errorMessage != null && noticeState.messages.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            Text(
              context.l10n.loadFailed,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 32),
              child: Text(
                noticeState.errorMessage!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.grey[600],
                ),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () => ref.read(noticeProvider.notifier).refresh(),
              icon: const Icon(Icons.refresh),
              label: Text(context.l10n.retry),
            ),
          ],
        ),
      );
    }
    
    if (noticeState.messages.isEmpty) {
      return RefreshIndicator(
        backgroundColor: Theme.of(context).cardColor,
        color: Theme.of(context).primaryColor,
        onRefresh: () => ref.read(noticeProvider.notifier).refresh(),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.notifications_none, size: 80, color: Colors.grey[400]),
                    const SizedBox(height: 16),
                    Text(
                      context.l10n.noNotices,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      context.l10n.noNoticesSubtitle,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.white38
                            : Colors.grey[600],
                      ),
                    ),
                    const SizedBox(height: 20),
                    OutlinedButton.icon(
                      onPressed: () => ref.read(noticeProvider.notifier).refresh(),
                      icon: const Icon(Icons.refresh),
                      label: Text(context.l10n.retry),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }
    
    final groups = groupNoticesBySender(noticeState.messages);
    return RefreshIndicator(
      backgroundColor: Theme.of(context).cardColor,
      color: Theme.of(context).primaryColor,
      onRefresh: () => ref.read(noticeProvider.notifier).refresh(),
      child: ListView.builder(
        controller: _scrollController,
        itemCount: groups.length + (noticeState.hasMore ? 1 : 0),
        padding: EdgeInsets.zero,
        itemBuilder: (context, index) {
          if (index == groups.length) {
            return _buildLoadMoreIndicator(noticeState);
          }
          final group = groups[index];
          return _buildSenderGroupCard(group, isLargeScreen: isLargeScreen);
        },
      ),
    );
  }

  Widget _buildLoadMoreIndicator(NoticeState noticeState) {
    return Padding(
      padding: const EdgeInsets.all(16.0),
      child: Center(
        child: noticeState.isLoadingMore
            ? Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 12),
                  Text(context.l10n.loadingMore, style: const TextStyle(color: Colors.grey)),
                ],
              )
            : noticeState.hasMore 
                ? const SizedBox.shrink()
                : Text(context.l10n.noMoreNotices, style: const TextStyle(color: Colors.grey)),
      ),
    );
  }
  
  Widget _buildSenderGroupCard(
    NoticeSenderGroup group, {
    required bool isLargeScreen,
  }) {
    final latest = group.latestMessage;
    // 提取时间 (仅显示时分或月日)
    String timeDisplay = latest.sendTime;
    try {
      final parts = latest.sendTime.split(' ');
      if (parts.length > 1) {
        final date = parts[0];
        final time = parts[1];
        final now = DateTime.now();
        final today =
            '${now.year}-${_twoDigits(now.month)}-${_twoDigits(now.day)}';
        timeDisplay = (date == today) ? time.substring(0, 5) : date.substring(5);
      }
    } catch (_) {}

    final displayName =
        group.senderName.isEmpty ? context.l10n.systemNotice : group.senderName;
    final initial =
        displayName.isNotEmpty ? displayName[0] : context.l10n.noticeTagNotice;
    final avatarColor =
        Colors.primaries[displayName.hashCode % Colors.primaries.length];
    final colorScheme = Theme.of(context).colorScheme;
    final hasUnread = group.hasUnread;

    return Padding(
      padding: isLargeScreen
          ? const EdgeInsets.symmetric(horizontal: 10, vertical: 2)
          : EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () {
            AppNavigator.push(
              context,
              '/notice_sender',
              extra: (groupKey: group.groupKey, senderName: group.senderName),
              fallbackBuilder: (_) => NoticeSenderScreen(
                groupKey: group.groupKey,
                fallbackSenderName: group.senderName,
              ),
            );
          },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // 左侧头像
                  NoticeSenderAvatar(
                    senderName: displayName,
                    avatarUrl: group.createrPic,
                    initial: initial,
                    backgroundColor: avatarColor,
                  ),
                  const SizedBox(width: 14),
                  // 中间内容
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                displayName,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: hasUnread
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: hasUnread
                                      ? colorScheme.onSurface
                                      : colorScheme.onSurface
                                          .withValues(alpha: 0.78),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const SizedBox(width: 8),
                            // 最新通知时间
                            Text(
                              timeDisplay,
                              style: TextStyle(
                                fontSize: 12,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        // 最新通知标题 + 主题色未读圆点
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                latest.title,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: hasUnread
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: hasUnread
                                      ? colorScheme.onSurface
                                      : colorScheme.onSurfaceVariant,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (hasUnread) ...[
                              const SizedBox(width: 8),
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: colorScheme.primary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
    );
  }

  String _twoDigits(int n) => n.toString().padLeft(2, '0');
  

}
