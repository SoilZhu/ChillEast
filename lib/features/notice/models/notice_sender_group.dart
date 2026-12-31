import 'package:chilleast_core/chilleast_core.dart';

/// Aggregated view of all loaded notices from the same sender.
class NoticeSenderGroup {
  const NoticeSenderGroup({
    required this.groupKey,
    required this.senderName,
    required this.messages,
    this.createrPic,
    this.createrPuid,
  });

  final String groupKey;
  final String senderName;
  final List<MessageModel> messages;
  final String? createrPic;
  final int? createrPuid;

  MessageModel get latestMessage => messages.first;

  int get unreadCount => messages.where((m) => !m.isRead).length;

  bool get hasUnread => unreadCount > 0;
}

/// Computes a stable grouping key for [message].
///
/// Prefers `createrPuid` when available to avoid merging different teachers
/// with the same name. Falls back to trimmed `createrName`, merging
/// `运维平台` and `《运维平台》`.
String noticeSenderGroupKey(MessageModel message) {
  final puid = message.createrPuid;
  if (puid != null && puid > 0) {
    return 'puid:$puid';
  }
  final name = _normalizeSenderName(message.createrName);
  return 'name:$name';
}

String _normalizeSenderName(String raw) {
  final trimmed = raw.trim();
  if (trimmed == '《运维平台》') return '运维平台';
  return trimmed;
}

/// Groups [messages] by sender while preserving the order of each group's
/// latest message (most recent first).
List<NoticeSenderGroup> groupNoticesBySender(List<MessageModel> messages) {
  final buckets = <String, List<MessageModel>>{};
  final orderedKeys = <String>[];

  for (final msg in messages) {
    final key = noticeSenderGroupKey(msg);
    final list = buckets.putIfAbsent(key, () {
      orderedKeys.add(key);
      return <MessageModel>[];
    });
    list.add(msg);
  }

  final groups = <NoticeSenderGroup>[];
  for (final key in orderedKeys) {
    final list = buckets[key]!;
    list.sort((a, b) => b.sendTime.compareTo(a.sendTime));

    final firstWithName = list.firstWhere(
      (m) => m.createrName.trim().isNotEmpty,
      orElse: () => list.first,
    );
    final firstWithPic = list.cast<MessageModel?>().firstWhere(
          (m) => m?.createrPic != null && m!.createrPic!.isNotEmpty,
          orElse: () => null,
        );
    final firstWithPuid = list.cast<MessageModel?>().firstWhere(
          (m) => (m?.createrPuid ?? 0) > 0,
          orElse: () => null,
        );

    groups.add(
      NoticeSenderGroup(
        groupKey: key,
        senderName: firstWithName.createrName.trim(),
        messages: List.unmodifiable(list),
        createrPic: firstWithPic?.createrPic,
        createrPuid: firstWithPuid?.createrPuid,
      ),
    );
  }

  groups.sort(
    (a, b) => b.latestMessage.sendTime.compareTo(a.latestMessage.sendTime),
  );
  return groups;
}
