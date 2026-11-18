import 'json_utils.dart';
import 'models.dart';

class VoiceReadProbe {
  const VoiceReadProbe({required this.msgId, required this.createdDate});

  final int msgId;
  final int createdDate;

  Map<String, Object?> toJson() => {'msgId': msgId, 'createdDate': createdDate};
}

class MessageReadStatus {
  const MessageReadStatus({
    required this.lastReadMsgId,
    required this.readMsgIds,
  });

  final int lastReadMsgId;
  final Set<int> readMsgIds;

  factory MessageReadStatus.fromJson(Map<String, Object?> json) {
    return MessageReadStatus(
      lastReadMsgId: asInt(json['lastReadMsgId']),
      readMsgIds: asList(json['readMsgIds'], asInt).toSet(),
    );
  }

  bool isMessageRead(ChatMessage message) {
    if (message.msgId <= 0) return false;
    return message.msgId <= lastReadMsgId || readMsgIds.contains(message.msgId);
  }
}

class GroupMemberAck {
  const GroupMemberAck({required this.userId, required this.msgId});

  final int userId;
  final int msgId;

  factory GroupMemberAck.fromJson(Map<String, Object?> json) {
    return GroupMemberAck(
      userId: asInt(json['userId']),
      msgId: asInt(json['msgId']),
    );
  }
}

class GroupMembersAcks {
  const GroupMembersAcks({required this.acks});

  final List<GroupMemberAck> acks;

  factory GroupMembersAcks.fromJsonValue(Object? value) {
    final rawAcks = value is List ? value : asObject(value)['acks'];
    return GroupMembersAcks(
      acks: asList(
        rawAcks,
        (item) => GroupMemberAck.fromJson(asObject(item)),
      ).where((ack) => ack.userId > 0).toList(growable: false),
    );
  }
}

enum MessageReadReceiptKind { single, group }

class MessageReadReceipt {
  const MessageReadReceipt.single({required this.read})
    : kind = MessageReadReceiptKind.single,
      readCount = 0,
      unreadCount = 0,
      readMemberIds = const [],
      unreadMemberIds = const [];

  const MessageReadReceipt.group({
    required this.readCount,
    required this.unreadCount,
    this.readMemberIds = const [],
    this.unreadMemberIds = const [],
  }) : kind = MessageReadReceiptKind.group,
       read = false;

  final MessageReadReceiptKind kind;
  final bool read;
  final int readCount;
  final int unreadCount;
  final List<int> readMemberIds;
  final List<int> unreadMemberIds;

  int get totalCount => readCount + unreadCount;

  bool get allRead {
    return switch (kind) {
      MessageReadReceiptKind.single => read,
      MessageReadReceiptKind.group => totalCount > 0 && unreadCount == 0,
    };
  }

  bool get hasAnyRead {
    return switch (kind) {
      MessageReadReceiptKind.single => read,
      MessageReadReceiptKind.group => readCount > 0,
    };
  }
}

class MessageReadReceiptCalculator {
  const MessageReadReceiptCalculator._();

  static MessageReadReceipt? resolve({
    required ChatMessage message,
    required int currentUserId,
    required SessionRef? selectedSession,
    required MessageReadStatus? singleStatus,
    required GroupInfo? group,
    required Map<int, int>? groupMemberMaxReadMsgIds,
    required bool groupAcksLoaded,
  }) {
    if (!_canShowReadReceipt(message, currentUserId)) return null;
    if (selectedSession != null &&
        (message.sessionId != selectedSession.id ||
            message.sessionType != selectedSession.type)) {
      return null;
    }

    return switch (message.sessionType) {
      SessionType.single => MessageReadReceipt.single(
        read: singleStatus?.isMessageRead(message) ?? message.read,
      ),
      SessionType.group => _groupReceipt(
        message: message,
        currentUserId: currentUserId,
        group: group,
        memberMaxReadMsgIds: groupMemberMaxReadMsgIds,
        acksLoaded: groupAcksLoaded,
      ),
    };
  }

  static MessageReadReceipt? _groupReceipt({
    required ChatMessage message,
    required int currentUserId,
    required GroupInfo? group,
    required Map<int, int>? memberMaxReadMsgIds,
    required bool acksLoaded,
  }) {
    if (!acksLoaded || group == null || group.id != message.sessionId) {
      return null;
    }

    var readCount = 0;
    var unreadCount = 0;
    final readMemberIds = <int>[];
    final unreadMemberIds = <int>[];
    final readMap = memberMaxReadMsgIds ?? const <int, int>{};
    for (final member in group.members) {
      if (member.userId <= 0 || member.userId == currentUserId) continue;
      if (!_memberInSessionAt(member, message.createdTime)) continue;
      final maxReadMsgId = readMap[member.userId] ?? 0;
      if (maxReadMsgId >= message.msgId) {
        readCount += 1;
        readMemberIds.add(member.userId);
      } else {
        unreadCount += 1;
        unreadMemberIds.add(member.userId);
      }
    }
    if (readCount + unreadCount == 0) return null;
    return MessageReadReceipt.group(
      readCount: readCount,
      unreadCount: unreadCount,
      readMemberIds: List.unmodifiable(readMemberIds),
      unreadMemberIds: List.unmodifiable(unreadMemberIds),
    );
  }

  static bool _canShowReadReceipt(ChatMessage message, int currentUserId) {
    if (!message.isMine(currentUserId) || message.msgId <= 0) return false;
    if (message.kind == MessageKind.mode) return false;
    final typeName = message.typeName.trim().toUpperCase();
    if (typeName == 'SYSTEM_MSG' || typeName == 'EXTEND_MSG') return false;
    final status = message.status.trim().toUpperCase();
    return status.isEmpty || status == 'OK';
  }

  static bool _memberInSessionAt(GroupMember member, int createdTime) {
    final status = member.status.trim().toUpperCase();
    final joinedBeforeMessage = member.joinTime < createdTime;
    if (status.isEmpty || status == 'OK') return joinedBeforeMessage;
    return joinedBeforeMessage && member.leaveTime > createdTime;
  }
}
