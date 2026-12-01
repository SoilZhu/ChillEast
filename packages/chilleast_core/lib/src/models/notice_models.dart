/// Chaoxing notice message model.
class MessageModel {
  const MessageModel({
    required this.idCode,
    required this.title,
    required this.content,
    required this.createrName,
    required this.sendTime,
    required this.isRead,
    required this.hasRedDot,
    required this.countAll,
    required this.countRead,
    this.uuid = '',
  });

  final String idCode;
  final String title;
  final String content;
  final String createrName;
  final String sendTime;
  final bool isRead;
  final bool hasRedDot;
  final int countAll;
  final int countRead;
  final String uuid;

  /// Parses legacy fusion-portal JSON format.
  factory MessageModel.fromJson(Map<String, dynamic> json) {
    return MessageModel(
      idCode: json['idCode']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      createrName: json['createrName']?.toString() ?? '',
      sendTime: json['sendTime']?.toString() ?? '',
      isRead: json['isRead'] == '1' || json['isRead'] == true,
      hasRedDot: json['redDot'] == '0',
      countAll: _parseInt(json['countAll']),
      countRead: _parseInt(json['countRead']),
      uuid: json['uuid']?.toString() ?? '',
    );
  }

  /// Parses Chaoxing notice API JSON format.
  factory MessageModel.fromChaoxingJson(Map<String, dynamic> json) {
    final insertTime = _parseInt(json['insertTime']);
    final dateTime = insertTime > 0
        ? DateTime.fromMillisecondsSinceEpoch(insertTime)
        : DateTime.now();
    final sendTimeStr =
        '${dateTime.year}-${_twoDigits(dateTime.month)}-${_twoDigits(dateTime.day)} '
        '${_twoDigits(dateTime.hour)}:${_twoDigits(dateTime.minute)}';

    final isReadValue = _parseInt(json['isread']);
    final countAll = _parseInt(json['count_all']);
    final countRead = _parseInt(json['count_read']);

    return MessageModel(
      idCode: json['idCode']?.toString() ?? '',
      title: _extractTitle(json),
      content: json['content']?.toString() ?? '',
      createrName: json['createrName']?.toString() ?? '',
      sendTime: sendTimeStr,
      isRead: isReadValue == 1,
      hasRedDot: isReadValue == 0,
      countAll: countAll,
      countRead: countRead,
      uuid: json['uuid']?.toString() ?? '',
    );
  }

  static String _extractTitle(Map<String, dynamic> json) {
    final attachment = json['attachment']?.toString();
    if (attachment != null && attachment.isNotEmpty) {
      final titleRegex = RegExp(r'"title"\s*:\s*"([^"]+)"');
      final match = titleRegex.firstMatch(attachment);
      if (match != null && match.group(1) != null) {
        return match.group(1)!;
      }
    }

    final content = json['content']?.toString() ?? '';
    if (content.isNotEmpty) {
      final lines = content.split(RegExp(r'\r?\n'));
      if (lines.isNotEmpty && lines[0].isNotEmpty) {
        final firstLine = lines[0];
        return firstLine.length > 50
            ? '${firstLine.substring(0, 50)}...'
            : firstLine;
      }
    }

    return '无标题';
  }

  static int _parseInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  static String _twoDigits(int n) => n.toString().padLeft(2, '0');

  Map<String, dynamic> toJson() => {
        'idCode': idCode,
        'title': title,
        'content': content,
        'createrName': createrName,
        'sendTime': sendTime,
        'isRead': isRead ? '1' : '0',
        'redDot': hasRedDot ? '0' : '1',
        'countAll': countAll,
        'countRead': countRead,
        if (uuid.isNotEmpty) 'uuid': uuid,
      };

  @override
  String toString() =>
      'MessageModel(title: $title, sender: $createrName, time: $sendTime, read: $isRead)';
}

/// Paginated notice list response.
class NoticeResult {
  const NoticeResult({
    required this.messages,
    this.nextLastValue,
    this.hasMore = true,
  });

  final List<MessageModel> messages;
  final String? nextLastValue;
  final bool hasMore;
}
