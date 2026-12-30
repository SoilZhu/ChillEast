import 'package:ChillEast/features/notice/models/notice_sender_group.dart';
import 'package:chilleast_core/chilleast_core.dart';
import 'package:flutter_test/flutter_test.dart';

MessageModel _msg({
  required String id,
  required String sender,
  required String title,
  required String sendTime,
  bool isRead = false,
  int? puid,
  String? pic,
}) {
  return MessageModel(
    idCode: id,
    title: title,
    content: '正文 $id',
    createrName: sender,
    sendTime: sendTime,
    isRead: isRead,
    hasRedDot: !isRead,
    countAll: 1,
    countRead: isRead ? 1 : 0,
    uuid: 'u-$id',
    createrPuid: puid,
    createrPic: pic,
  );
}

void main() {
  test('groups messages by createrPuid and keeps different puids separate', () {
    final groups = groupNoticesBySender([
      _msg(
        id: '1',
        sender: '张老师',
        title: '旧通知',
        sendTime: '2026-12-20 10:00',
        puid: 1001,
        isRead: true,
      ),
      _msg(
        id: '2',
        sender: '张老师',
        title: '新通知',
        sendTime: '2026-12-23 12:00',
        puid: 1001,
        pic: 'https://photo.chaoxing.com/p/1001_120',
        isRead: false,
      ),
      _msg(
        id: '3',
        sender: '张老师',
        title: '同名不同人',
        sendTime: '2026-12-22 09:00',
        puid: 2002,
        isRead: true,
      ),
    ]);

    expect(groups, hasLength(2));
    expect(groups[0].groupKey, 'puid:1001');
    expect(groups[0].messages, hasLength(2));
    expect(groups[0].latestMessage.idCode, '2');
    expect(groups[0].createrPic, 'https://photo.chaoxing.com/p/1001_120');
    expect(groups[0].unreadCount, 1);
    expect(groups[0].hasUnread, isTrue);

    expect(groups[1].groupKey, 'puid:2002');
    expect(groups[1].messages, hasLength(1));
    expect(groups[1].hasUnread, isFalse);
  });

  test('merges 运维平台 and 《运维平台》 when puid is missing', () {
    final groups = groupNoticesBySender([
      _msg(
        id: 'a',
        sender: '运维平台',
        title: 'A',
        sendTime: '2026-12-21 08:00',
      ),
      _msg(
        id: 'b',
        sender: '《运维平台》',
        title: 'B',
        sendTime: '2026-12-22 08:00',
      ),
    ]);

    expect(groups, hasLength(1));
    expect(groups.first.messages.map((m) => m.idCode), ['b', 'a']);
  });
}
