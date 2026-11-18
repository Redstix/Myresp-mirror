import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/data/read_receipts.dart';

void main() {
  test('parses single read status response', () {
    final status = MessageReadStatus.fromJson({
      'lastReadMsgId': 10,
      'readMsgIds': [12, '13'],
    });

    expect(status.lastReadMsgId, 10);
    expect(status.readMsgIds, {12, 13});
    expect(status.isMessageRead(_message(msgId: 9)), isTrue);
    expect(status.isMessageRead(_message(msgId: 12)), isTrue);
    expect(status.isMessageRead(_message(msgId: 11)), isFalse);
  });

  test('parses group member ack response object', () {
    final acks = GroupMembersAcks.fromJsonValue({
      'acks': [
        {'userId': 3, 'msgId': 20},
        {'userId': '4', 'msgId': '21'},
      ],
    });

    expect(acks.acks.map((ack) => ack.userId), [3, 4]);
    expect(acks.acks.map((ack) => ack.msgId), [20, 21]);
  });

  test('resolves single chat receipt from max read id', () {
    final receipt = MessageReadReceiptCalculator.resolve(
      message: _message(sessionType: SessionType.single, msgId: 10),
      currentUserId: 7,
      selectedSession: const SessionRef(id: 42, type: SessionType.single),
      singleStatus: const MessageReadStatus(lastReadMsgId: 10, readMsgIds: {}),
      group: null,
      groupMemberMaxReadMsgIds: null,
      groupAcksLoaded: false,
    );

    expect(receipt?.kind, MessageReadReceiptKind.single);
    expect(receipt?.read, isTrue);
  });

  test('does not show receipt for incoming messages', () {
    final receipt = MessageReadReceiptCalculator.resolve(
      message: _message(fromId: 3, msgId: 10),
      currentUserId: 7,
      selectedSession: const SessionRef(id: 42, type: SessionType.group),
      singleStatus: null,
      group: null,
      groupMemberMaxReadMsgIds: null,
      groupAcksLoaded: false,
    );

    expect(receipt, isNull);
  });

  test('does not show receipt for non-ok or system messages', () {
    final sentReceipt = MessageReadReceiptCalculator.resolve(
      message: _message(status: 'SENT'),
      currentUserId: 7,
      selectedSession: const SessionRef(id: 42, type: SessionType.group),
      singleStatus: null,
      group: _group(),
      groupMemberMaxReadMsgIds: const {3: 10},
      groupAcksLoaded: true,
    );
    final systemReceipt = MessageReadReceiptCalculator.resolve(
      message: _message(typeName: 'SYSTEM_MSG'),
      currentUserId: 7,
      selectedSession: const SessionRef(id: 42, type: SessionType.group),
      singleStatus: null,
      group: _group(),
      groupMemberMaxReadMsgIds: const {3: 10},
      groupAcksLoaded: true,
    );

    expect(sentReceipt, isNull);
    expect(systemReceipt, isNull);
  });

  test('resolves group receipt using members active at message time', () {
    final createdAt = DateTime(2026, 6, 6, 9, 30).millisecondsSinceEpoch;
    final receipt = MessageReadReceiptCalculator.resolve(
      message: _message(msgId: 10, createdTime: createdAt),
      currentUserId: 7,
      selectedSession: const SessionRef(id: 42, type: SessionType.group),
      singleStatus: null,
      group: GroupInfo(
        id: 42,
        type: 'CLASS',
        name: 'Math Group',
        creator: 7,
        tags: const [],
        members: [
          GroupMember(
            userId: 7,
            joinTime: createdAt - 1000,
            leaveTime: 0,
            status: 'OK',
          ),
          GroupMember(
            userId: 3,
            joinTime: createdAt - 1000,
            leaveTime: 0,
            status: 'OK',
          ),
          GroupMember(
            userId: 4,
            joinTime: createdAt - 1000,
            leaveTime: 0,
            status: 'OK',
          ),
          GroupMember(
            userId: 5,
            joinTime: createdAt - 1000,
            leaveTime: createdAt + 1000,
            status: 'LEFT',
          ),
          GroupMember(
            userId: 6,
            joinTime: createdAt + 1000,
            leaveTime: 0,
            status: 'OK',
          ),
        ],
      ),
      groupMemberMaxReadMsgIds: const {3: 10, 4: 9, 5: 11},
      groupAcksLoaded: true,
    );

    expect(receipt?.kind, MessageReadReceiptKind.group);
    expect(receipt?.readCount, 2);
    expect(receipt?.unreadCount, 1);
    expect(receipt?.readMemberIds, [3, 5]);
    expect(receipt?.unreadMemberIds, [4]);
    expect(receipt?.allRead, isFalse);
  });
}

GroupInfo _group() {
  final createdAt = DateTime(2026, 6, 6, 9, 30).millisecondsSinceEpoch;
  return GroupInfo(
    id: 42,
    type: 'CLASS',
    name: 'Math Group',
    creator: 7,
    tags: const [],
    members: [
      GroupMember(
        userId: 7,
        joinTime: createdAt - 1000,
        leaveTime: 0,
        status: 'OK',
      ),
      GroupMember(
        userId: 3,
        joinTime: createdAt - 1000,
        leaveTime: 0,
        status: 'OK',
      ),
    ],
  );
}

ChatMessage _message({
  int fromId = 7,
  int msgId = 1,
  int? createdTime,
  SessionType sessionType = SessionType.group,
  String status = 'OK',
  String? typeName,
}) {
  final kind = sessionType == SessionType.group
      ? MessageKind.groupText
      : MessageKind.singleText;
  return ChatMessage(
    fromId: fromId,
    sessionId: 42,
    toId: 42,
    sessionType: sessionType,
    token: 'token-$msgId',
    msgId: msgId,
    kind: typeName == null ? kind : MessageKind.fromWire(typeName),
    typeName: typeName ?? kind.wireName,
    content: 'hello',
    createdTime:
        createdTime ?? DateTime(2026, 6, 6, 9, 30).millisecondsSinceEpoch,
    status: status,
    extend: '',
    sendTime: 0,
    flag: 0,
    read: false,
  );
}
