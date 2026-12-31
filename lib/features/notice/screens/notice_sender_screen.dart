import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/router/app_navigator.dart';
import '../../../core/utils/l10n_extension.dart';
import '../models/notice_sender_group.dart';
import '../providers/notice_provider.dart';
import '../widgets/notice_sender_avatar.dart';
import 'notice_detail_screen.dart';

/// Secondary page showing all loaded notices from a single sender.
class NoticeSenderScreen extends ConsumerWidget {
  const NoticeSenderScreen({
    super.key,
    required this.groupKey,
    this.fallbackSenderName = '',
    this.isEmbedded = false,
    this.onClose,
    this.onSelectNotice,
    this.selectedNoticeId,
  });

  final String groupKey;
  final String fallbackSenderName;
  final bool isEmbedded;
  final VoidCallback? onClose;
  final ValueChanged<String>? onSelectNotice;
  final String? selectedNoticeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final noticeState = ref.watch(noticeProvider);
    final groups = groupNoticesBySender(noticeState.messages);
    final group = groups.cast<NoticeSenderGroup?>().firstWhere(
          (g) => g?.groupKey == groupKey,
          orElse: () => null,
        );

    final rawName = group?.senderName.isNotEmpty == true
        ? group!.senderName
        : fallbackSenderName;
    final displayName =
        rawName.isNotEmpty ? rawName : context.l10n.systemNotice;
    final initial =
        displayName.isNotEmpty ? displayName[0] : context.l10n.noticeTagNotice;
    final avatarColor =
        Colors.primaries[displayName.hashCode % Colors.primaries.length];
    final messages = group?.messages ?? const <MessageModel>[];

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        leading: isEmbedded
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                onPressed: onClose,
              )
            : null,
        automaticallyImplyLeading: !isEmbedded,
        titleSpacing: isEmbedded ? 4 : 0,
        title: Row(
          children: [
            NoticeSenderAvatar(
              senderName: displayName,
              avatarUrl: group?.createrPic,
              initial: initial,
              backgroundColor: avatarColor,
              radius: 16,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                displayName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
      body: messages.isEmpty
          ? Center(
              child: Text(
                context.l10n.noticeNotFound,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: () => ref.read(noticeProvider.notifier).refresh(),
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: messages.length,
                separatorBuilder: (context, index) => Divider(
                  height: 1,
                  thickness: 0.5,
                  indent: 20,
                  endIndent: 20,
                  color: Theme.of(context)
                      .colorScheme
                      .outlineVariant
                      .withValues(alpha: 0.45),
                ),
                itemBuilder: (context, index) =>
                    _buildNoticeItem(context, messages[index]),
              ),
            ),
    );
  }

  Widget _buildNoticeItem(BuildContext context, MessageModel message) {
    final colorScheme = Theme.of(context).colorScheme;
    final isSelected =
        selectedNoticeId != null && selectedNoticeId == message.idCode;
    final timeDisplay = _formatTime(message.sendTime);
    final summary = message.content
        .replaceAll(RegExp(r'<[^>]*>|&[^;]+;'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    return Material(
      color: isSelected
          ? colorScheme.primary.withValues(alpha: 0.08)
          : Colors.transparent,
      child: InkWell(
        onTap: () {
          if (onSelectNotice != null) {
            onSelectNotice!(message.idCode);
          } else {
            AppNavigator.push(
              context,
              '/notice_detail',
              extra: message.idCode,
              fallbackBuilder: (_) => NoticeDetailScreen(
                noticeId: message.idCode,
              ),
            );
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      message.title,
                      style: TextStyle(
                        fontSize: 16,
                        height: 1.35,
                        fontWeight:
                            message.isRead ? FontWeight.w500 : FontWeight.w700,
                        color: message.isRead
                            ? colorScheme.onSurface.withValues(alpha: 0.72)
                            : colorScheme.onSurface,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      timeDisplay,
                      style: TextStyle(
                        fontSize: 12,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              if (summary.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        summary,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          color: colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.75),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (!message.isRead) ...[
                      const SizedBox(width: 10),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ] else if (!message.isRead) ...[
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  String _formatTime(String sendTime) {
    try {
      final parts = sendTime.split(' ');
      if (parts.length > 1) {
        final date = parts[0];
        final time = parts[1];
        final now = DateTime.now();
        final today =
            '${now.year}-${_twoDigits(now.month)}-${_twoDigits(now.day)}';
        return (date == today) ? time.substring(0, 5) : date.substring(5);
      }
    } catch (_) {}
    return sendTime;
  }

  String _twoDigits(int n) => n.toString().padLeft(2, '0');
}
