import 'dart:convert';

import 'json_utils.dart';

enum SessionType {
  single('SINGLE'),
  group('GROUP');

  const SessionType(this.wireName);

  final String wireName;

  int get sendCode => this == group ? 1 : 0;

  static SessionType fromWire(String value) {
    return value == group.wireName ? group : single;
  }
}

enum MessageKind {
  singleText('SINGLE_TEXT'),
  groupText('GROUP_TEXT'),
  singleImage('SINGLE_IMAGE'),
  groupImage('GROUP_IMAGE'),
  singleFile('SINGLE_FILE'),
  groupFile('GROUP_FILE'),
  singleAudio('SINGLE_AUDIO'),
  groupAudio('GROUP_AUDIO'),
  singleVideo('SINGLE_VIDEO'),
  groupVideo('GROUP_VIDEO'),
  singleNote('SINGLE_NOTE'),
  groupNote('GROUP_NOTE'),
  singleRes('SINGLE_RES'),
  groupRes('GROUP_RES'),
  mode('MODE'),
  unknown('UNKNOWN');

  const MessageKind(this.wireName);

  final String wireName;

  bool get isText => this == singleText || this == groupText;

  bool get isImage => this == singleImage || this == groupImage;

  bool get isAudio => this == singleAudio || this == groupAudio;

  bool get isVideo => this == singleVideo || this == groupVideo;

  bool get isNote => this == singleNote || this == groupNote;

  bool get isFile => this == singleFile || this == groupFile;

  bool get isResource => this == singleRes || this == groupRes;

  static MessageKind fromWire(String value) {
    for (final kind in values) {
      if (kind.wireName == value) return kind;
    }
    return unknown;
  }
}

class SessionRef {
  const SessionRef({required this.id, required this.type});

  final int id;
  final SessionType type;

  String get storageKey => '${type.wireName}:$id';

  factory SessionRef.fromJson(Map<String, Object?> json) {
    return SessionRef(
      id: asInt(json['id']),
      type: SessionType.fromWire(asString(json['type'])),
    );
  }

  Map<String, Object?> toJson() {
    return {'id': id, 'type': type.wireName};
  }

  @override
  bool operator ==(Object other) {
    return other is SessionRef && other.id == id && other.type == type;
  }

  @override
  int get hashCode => Object.hash(id, type);
}

class UserInfo {
  const UserInfo({
    required this.userId,
    required this.schoolId,
    required this.schoolName,
    required this.roles,
    required this.name,
    required this.sex,
    this.email = '',
    this.mobile = '',
    this.qq = '',
    this.nick = '',
    this.avatar = '',
    this.avatarMd5 = '',
    this.qrCode = '',
  });

  final int userId;
  final int schoolId;
  final String schoolName;
  final List<String> roles;
  final String email;
  final String mobile;
  final String qq;
  final String name;
  final String nick;
  final int sex;
  final String avatar;
  final String avatarMd5;
  final String qrCode;

  String get displayName => nick.isNotEmpty ? nick : name;

  factory UserInfo.fromJson(Map<String, Object?> json) {
    return UserInfo(
      userId: asInt(json['userId']),
      schoolId: asInt(json['schoolId']),
      schoolName: asString(json['schoolName']),
      roles: asList(json['roles'], (item) => asString(item)),
      email: asString(json['email']),
      mobile: asString(json['mobile']),
      qq: asString(json['qq']),
      name: asString(json['name']),
      nick: asString(json['nick']),
      sex: asInt(json['sex']),
      avatar: asString(json['avatar']),
      avatarMd5: asString(json['avatarMd5']),
      qrCode: asString(json['qrCode']),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'userId': userId,
      'schoolId': schoolId,
      'schoolName': schoolName,
      'roles': roles,
      'email': email,
      'mobile': mobile,
      'qq': qq,
      'name': name,
      'nick': nick,
      'sex': sex,
      'avatar': avatar,
      'avatarMd5': avatarMd5,
      'qrCode': qrCode,
    };
  }
}

class ContactProfile {
  const ContactProfile({
    required this.userId,
    required this.name,
    required this.avatar,
    required this.roles,
    required this.schoolName,
    required this.className,
    required this.remarkName,
  });

  final int userId;
  final String name;
  final String avatar;
  final List<String> roles;
  final String schoolName;
  final String className;
  final String remarkName;

  String get displayName => name.isNotEmpty ? name : remarkName;

  factory ContactProfile.fromUser(UserInfo user) {
    return ContactProfile(
      userId: user.userId,
      name: user.displayName,
      avatar: user.avatar,
      roles: user.roles,
      schoolName: user.schoolName,
      className: '',
      remarkName: '',
    );
  }

  factory ContactProfile.fromJson(Map<String, Object?> json) {
    final isCachedShape =
        json.containsKey('userId') &&
        !json.containsKey('id') &&
        !json.containsKey('joinClasses') &&
        !json.containsKey('joinedClasses') &&
        !json.containsKey('profileTitleDto');
    if (isCachedShape) {
      return ContactProfile(
        userId: asInt(json['userId']),
        name: asString(json['name']),
        avatar: asString(json['avatar']),
        roles: asList(json['roles'], (item) => asString(item)),
        schoolName: asString(json['schoolName']),
        className: asString(json['className']),
        remarkName: asString(json['remarkName']),
      );
    }
    final joinClasses = asList(
      json['joinClasses'] ?? json['joinedClasses'],
      (item) => asObject(item),
    );
    final firstClass = joinClasses.isEmpty
        ? const <String, Object?>{}
        : joinClasses.first;
    final profileTitle = asObject(json['profileTitleDto']);
    return ContactProfile(
      userId: asInt(json['id'], fallback: asInt(json['userId'])),
      name: asString(json['name']),
      avatar: asString(json['avatar']),
      roles: asList(json['roles'], (item) => asString(item)),
      schoolName: asString(firstClass['schoolName']),
      className: asString(
        firstClass['className'],
        fallback: asString(firstClass['departmentName']),
      ),
      remarkName: asString(profileTitle['title']),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'userId': userId,
      'name': name,
      'avatar': avatar,
      'roles': roles,
      'schoolName': schoolName,
      'className': className,
      'remarkName': remarkName,
    };
  }

  ContactProfile merge(ContactProfile fallback) {
    return ContactProfile(
      userId: userId,
      name: name.isNotEmpty ? name : fallback.name,
      avatar: avatar.isNotEmpty ? avatar : fallback.avatar,
      roles: roles.isNotEmpty ? roles : fallback.roles,
      schoolName: schoolName.isNotEmpty ? schoolName : fallback.schoolName,
      className: className.isNotEmpty ? className : fallback.className,
      remarkName: remarkName.isNotEmpty ? remarkName : fallback.remarkName,
    );
  }
}

class SubjectInfo {
  const SubjectInfo({required this.code, required this.name});

  final int code;
  final String name;

  factory SubjectInfo.fromJson(Map<String, Object?> json) {
    return SubjectInfo(
      code: asInt(json['subjectCode']),
      name: asString(json['subjectName']),
    );
  }
}

class TeacherInfo {
  const TeacherInfo({
    required this.id,
    required this.name,
    required this.sex,
    required this.departed,
    required this.subjects,
  });

  final int id;
  final String name;
  final int sex;
  final bool departed;
  final List<SubjectInfo> subjects;

  factory TeacherInfo.fromJson(Map<String, Object?> json) {
    return TeacherInfo(
      id: asInt(json['id']),
      name: asString(json['name']),
      sex: asInt(json['sex']),
      departed: asBool(json['departed']),
      subjects: asList(
        json['subjects'],
        (item) => SubjectInfo.fromJson(asObject(item)),
      ),
    );
  }
}

class GroupCategory {
  const GroupCategory({
    required this.type,
    required this.groupId,
    required this.name,
    required this.abbr,
    required this.departed,
    required this.schoolId,
    required this.schoolName,
    required this.grade,
    required this.enrollYear,
  });

  final int type;
  final int groupId;
  final String name;
  final String abbr;
  final bool departed;
  final int schoolId;
  final String schoolName;
  final int grade;
  final int enrollYear;

  factory GroupCategory.fromJson(Map<String, Object?> json) {
    return GroupCategory(
      type: asInt(json['type']),
      groupId: asInt(json['groupId']),
      name: asString(json['name']),
      abbr: asString(json['abbr']),
      departed: asBool(json['departed']),
      schoolId: asInt(json['schoolId']),
      schoolName: asString(json['schoolName']),
      grade: asInt(json['grade']),
      enrollYear: asInt(json['enrollYear']),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'type': type,
      'groupId': groupId,
      'name': name,
      'abbr': abbr,
      'departed': departed,
      'schoolId': schoolId,
      'schoolName': schoolName,
      'grade': grade,
      'enrollYear': enrollYear,
    };
  }
}

class Relationship {
  const Relationship({
    required this.type,
    required this.groupId,
    required this.userId,
    required this.departed,
    required this.subjects,
  });

  final int type;
  final int groupId;
  final int userId;
  final bool departed;
  final List<String> subjects;

  factory Relationship.fromJson(Map<String, Object?> json) {
    return Relationship(
      type: asInt(json['type']),
      groupId: asInt(json['groupId']),
      userId: asInt(json['userId']),
      departed: asBool(json['departed']),
      subjects: asList(json['subjects'], (item) => asString(item)),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'type': type,
      'groupId': groupId,
      'userId': userId,
      'departed': departed,
      'subjects': subjects,
    };
  }
}

class ContactsResponse {
  const ContactsResponse({
    required this.selfUsers,
    required this.categories,
    required this.relationships,
    required this.users,
  });

  final List<UserInfo> selfUsers;
  final List<GroupCategory> categories;
  final List<Relationship> relationships;
  final List<UserInfo> users;

  UserInfo? get self => selfUsers.isEmpty ? null : selfUsers.first;

  factory ContactsResponse.fromJson(Map<String, Object?> json) {
    final selfResponse = asObject(json['selfResponse']);
    final groupResponse = asObject(json['groupResponse']);
    final relationshipResponse = asObject(json['relationshipResponse']);
    final userResponse = asObject(json['userResponse']);
    return ContactsResponse(
      selfUsers: asList(
        selfResponse['userInfos'],
        (item) => UserInfo.fromJson(asObject(item)),
      ),
      categories: asList(
        groupResponse['groups'],
        (item) => GroupCategory.fromJson(asObject(item)),
      ),
      relationships: asList(
        relationshipResponse['relationships'],
        (item) => Relationship.fromJson(asObject(item)),
      ),
      users: asList(
        userResponse['userInfos'],
        (item) => UserInfo.fromJson(asObject(item)),
      ),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'selfResponse': {
        'userInfos': [for (final user in selfUsers) user.toJson()],
      },
      'groupResponse': {
        'groups': [for (final category in categories) category.toJson()],
      },
      'relationshipResponse': {
        'relationships': [
          for (final relationship in relationships) relationship.toJson(),
        ],
      },
      'userResponse': {
        'userInfos': [for (final user in users) user.toJson()],
      },
    };
  }
}

class GroupTag {
  const GroupTag({required this.key, required this.value});

  final String key;
  final String value;

  factory GroupTag.fromJson(Map<String, Object?> json) {
    return GroupTag(key: asString(json['key']), value: asString(json['value']));
  }

  Map<String, Object?> toJson() {
    return {'key': key, 'value': value};
  }
}

class GroupMember {
  const GroupMember({
    required this.userId,
    required this.joinTime,
    required this.leaveTime,
    required this.status,
  });

  final int userId;
  final int joinTime;
  final int leaveTime;
  final String status;

  bool get isActive {
    final normalized = status.trim().toUpperCase();
    return normalized.isEmpty || normalized == 'OK';
  }

  factory GroupMember.fromJson(Map<String, Object?> json) {
    return GroupMember(
      userId: asInt(json['userId']),
      joinTime: asInt(json['joinTime']),
      leaveTime: asInt(json['leaveTime']),
      status: asString(json['status']),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'userId': userId,
      'joinTime': joinTime,
      'leaveTime': leaveTime,
      'status': status,
    };
  }
}

class GroupInfo {
  const GroupInfo({
    required this.id,
    required this.type,
    required this.name,
    required this.creator,
    required this.tags,
    required this.members,
  });

  final int id;
  final String type;
  final String name;
  final int creator;
  final List<GroupTag> tags;
  final List<GroupMember> members;

  SessionRef get session => SessionRef(id: id, type: SessionType.group);

  Iterable<GroupMember> get activeMembers {
    return members.where((member) => member.isActive);
  }

  GroupInfo copyWith({
    int? id,
    String? type,
    String? name,
    int? creator,
    List<GroupTag>? tags,
    List<GroupMember>? members,
  }) {
    return GroupInfo(
      id: id ?? this.id,
      type: type ?? this.type,
      name: name ?? this.name,
      creator: creator ?? this.creator,
      tags: tags ?? this.tags,
      members: members ?? this.members,
    );
  }

  factory GroupInfo.fromJson(Map<String, Object?> json) {
    return GroupInfo(
      id: asInt(json['id']),
      type: asString(json['type']),
      name: asString(json['name']),
      creator: asInt(json['creator']),
      tags: asList(json['tags'], (item) => GroupTag.fromJson(asObject(item))),
      members: asList(
        json['members'],
        (item) => GroupMember.fromJson(asObject(item)),
      ),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'type': type,
      'name': name,
      'creator': creator,
      'tags': [for (final tag in tags) tag.toJson()],
      'members': [for (final member in members) member.toJson()],
    };
  }
}

class GroupsResponse {
  const GroupsResponse({required this.groups});

  final List<GroupInfo> groups;

  factory GroupsResponse.fromJson(Map<String, Object?> json) {
    return GroupsResponse(
      groups: asList(
        json['groups'],
        (item) => GroupInfo.fromJson(asObject(item)),
      ),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'groups': [for (final group in groups) group.toJson()],
    };
  }
}

class RecentSessionsResponse {
  const RecentSessionsResponse({
    required this.lastTime,
    required this.sessions,
  });

  final int lastTime;
  final List<RecentSessionInfo> sessions;

  factory RecentSessionsResponse.fromJson(Map<String, Object?> json) {
    return RecentSessionsResponse(
      lastTime: asInt(json['lastTime']),
      sessions: asList(
        json['sessions'],
        (item) => RecentSessionInfo.fromJson(asObject(item)),
      ),
    );
  }
}

class RecentSessionInfo {
  const RecentSessionInfo({
    required this.session,
    required this.status,
    required this.updateTime,
    required this.topSortTime,
    required this.isTop,
    required this.muteNotifications,
    required this.passive,
    required this.closed,
    required this.assisting,
    required this.latestMessage,
  });

  final SessionRef session;
  final String status;
  final int updateTime;
  final int topSortTime;
  final int isTop;
  final String muteNotifications;
  final bool passive;
  final bool closed;
  final bool assisting;
  final ChatMessage? latestMessage;

  bool get pinned => isTop > 0;

  bool get muted => muteNotifications.trim().toUpperCase() == 'OPEN';

  int get sortTime {
    if (pinned && topSortTime > 0) return topSortTime;
    final latestTime = latestMessage?.createdTime ?? 0;
    if (latestTime > 0) return latestTime;
    return updateTime;
  }

  factory RecentSessionInfo.fromJson(Map<String, Object?> json) {
    final sessionId = asInt(json['sessionId']);
    final sessionType = SessionType.fromWire(asString(json['type']));
    return RecentSessionInfo(
      session: SessionRef(id: sessionId, type: sessionType),
      status: asString(json['status']),
      updateTime: asInt(json['updateTime']),
      topSortTime: asInt(json['topSortTime']),
      isTop: asInt(json['isTop']),
      muteNotifications: asString(json['muteNotifications']),
      passive: asBool(json['isPassive']),
      closed: asBool(json['isClosed']),
      assisting: asBool(json['isAssisting']),
      latestMessage: _latestMessageFromJson(json, sessionId, sessionType),
    );
  }

  static ChatMessage? _latestMessageFromJson(
    Map<String, Object?> json,
    int sessionId,
    SessionType sessionType,
  ) {
    final msgId = asInt(json['latestMsgId']);
    if (msgId <= 0) return null;
    final typeName = asString(
      json['latestMsgType'],
      fallback: MessageKind.unknown.wireName,
    );
    return ChatMessage(
      fromId: asInt(json['latestMsgFromUserId']),
      sessionId: sessionId,
      toId: sessionId,
      sessionType: sessionType,
      token: asString(json['latestMsgToken']),
      msgId: msgId,
      kind: MessageKind.fromWire(typeName),
      typeName: typeName,
      content: asString(json['latestMsgContent']),
      createdTime: asInt(json['latestMsgCreatedDate']),
      status: asString(json['latestMsgStatus']),
      extend: asString(json['latestMsgExtend']),
      sendTime: asInt(json['latestMsgSendTime']),
      flag: asInt(json['latestMsgFlag']),
      read: asBool(json['latestMsgIsRead']),
      quote: asString(json['latestMsgQuote']),
    );
  }
}

class UnreadMessagesResponse {
  const UnreadMessagesResponse({
    required this.version,
    required this.totalCounter,
    required this.sessions,
  });

  final int version;
  final int totalCounter;
  final List<UnreadSessionInfo> sessions;

  factory UnreadMessagesResponse.fromJson(Map<String, Object?> json) {
    return UnreadMessagesResponse(
      version: asInt(json['version']),
      totalCounter: asInt(json['totalCounter']),
      sessions: asList(
        json['unreadInfoList'],
        (item) => UnreadSessionInfo.fromJson(asObject(item)),
      ),
    );
  }
}

class UnreadSessionInfo {
  const UnreadSessionInfo({
    required this.session,
    required this.unreadCount,
    required this.latestMessage,
  });

  final SessionRef session;
  final int unreadCount;
  final ChatMessage? latestMessage;

  factory UnreadSessionInfo.fromJson(Map<String, Object?> json) {
    final sessionId = asInt(json['sessionId']);
    final sessionType = SessionType.fromWire(asString(json['sessionType']));
    return UnreadSessionInfo(
      session: SessionRef(id: sessionId, type: sessionType),
      unreadCount: asInt(json['unreadCount']),
      latestMessage: _latestMessageFromJson(json, sessionId, sessionType),
    );
  }

  static ChatMessage? _latestMessageFromJson(
    Map<String, Object?> json,
    int sessionId,
    SessionType sessionType,
  ) {
    final msgId = asInt(json['latestMsgId']);
    if (msgId <= 0) return null;
    final typeName = asString(
      json['latestMsgType'],
      fallback: MessageKind.unknown.wireName,
    );
    return ChatMessage(
      fromId: asInt(json['latestMsgFromUserId']),
      sessionId: sessionId,
      toId: sessionId,
      sessionType: sessionType,
      token: asString(json['latestMsgToken']),
      msgId: msgId,
      kind: MessageKind.fromWire(typeName),
      typeName: typeName,
      content: asString(json['latestMsgContent']),
      createdTime: asInt(json['latestMsgCreatedDate']),
      status: asString(json['latestMsgStatus']),
      extend: asString(json['latestMsgExtend']),
      sendTime: asInt(json['latestMsgSendTime']),
      flag: asInt(json['latestMsgFlag']),
      read: false,
    );
  }
}

class ChatMessage {
  ChatMessage({
    required this.fromId,
    required this.sessionId,
    required this.toId,
    required this.sessionType,
    required this.token,
    required this.msgId,
    required this.kind,
    required this.typeName,
    required this.content,
    required this.createdTime,
    required this.status,
    this.statusOperator = '',
    required this.extend,
    required this.sendTime,
    required this.flag,
    required this.read,
    this.quote = '',
    ChatMessagePayload? payload,
    ChatMessageQuote? quotedMessage,
  }) : createdAt = createdTime <= 0
           ? null
           : DateTime.fromMillisecondsSinceEpoch(createdTime),
       payload =
           payload ?? ChatMessagePayload.from(kind: kind, content: content),
       quotedMessage = quotedMessage ?? ChatMessageQuote.tryParse(quote);

  final int fromId;
  final int sessionId;
  final int toId;
  final SessionType sessionType;
  final String token;
  final int msgId;
  final MessageKind kind;
  final String typeName;
  final String content;
  final int createdTime;
  final String status;
  final String statusOperator;
  final String extend;
  final int sendTime;
  final int flag;
  final bool read;
  final String quote;
  final DateTime? createdAt;
  final ChatMessagePayload payload;
  final ChatMessageQuote? quotedMessage;

  SessionRef get session => SessionRef(id: sessionId, type: sessionType);

  bool isMine(int userId) => fromId == userId;

  bool get isRevoked => status.trim().toUpperCase().contains('REVOKE');

  ChatMessage copyWith({
    int? fromId,
    int? sessionId,
    int? toId,
    SessionType? sessionType,
    String? token,
    int? msgId,
    MessageKind? kind,
    String? typeName,
    String? content,
    int? createdTime,
    String? status,
    String? statusOperator,
    String? extend,
    int? sendTime,
    int? flag,
    bool? read,
    String? quote,
    ChatMessagePayload? payload,
    ChatMessageQuote? quotedMessage,
  }) {
    final nextKind = kind ?? this.kind;
    final nextContent = content ?? this.content;
    final nextQuote = quote ?? this.quote;
    return ChatMessage(
      fromId: fromId ?? this.fromId,
      sessionId: sessionId ?? this.sessionId,
      toId: toId ?? this.toId,
      sessionType: sessionType ?? this.sessionType,
      token: token ?? this.token,
      msgId: msgId ?? this.msgId,
      kind: nextKind,
      typeName: typeName ?? this.typeName,
      content: nextContent,
      createdTime: createdTime ?? this.createdTime,
      status: status ?? this.status,
      statusOperator: statusOperator ?? this.statusOperator,
      extend: extend ?? this.extend,
      sendTime: sendTime ?? this.sendTime,
      flag: flag ?? this.flag,
      read: read ?? this.read,
      quote: nextQuote,
      payload:
          payload ?? (kind != null || content != null ? null : this.payload),
      quotedMessage:
          quotedMessage ?? (quote != null ? null : this.quotedMessage),
    );
  }

  ChatMessage revokedBy(int operatorId, {DateTime? now}) {
    final revokeStatus = kind.isText
        ? 'REVOKE,${(now ?? DateTime.now()).millisecondsSinceEpoch}'
        : 'REVOKE';
    return copyWith(
      status: revokeStatus,
      statusOperator: operatorId > 0 ? operatorId.toString() : statusOperator,
    );
  }

  factory ChatMessage.fromJson(
    Map<String, Object?> json, {
    SessionRef? sessionFallback,
  }) {
    final typeName = asString(
      json['type'],
      fallback: asString(
        json['msgType'],
        fallback: MessageKind.unknown.wireName,
      ),
    );
    final fallbackSessionId = sessionFallback?.id ?? 0;
    final fallbackSessionType =
        sessionFallback?.type.wireName ?? SessionType.single.wireName;
    return ChatMessage(
      fromId: asInt(json['fromId']),
      sessionId: asInt(json['sessionId'], fallback: fallbackSessionId),
      toId: asInt(json['toId'], fallback: fallbackSessionId),
      sessionType: SessionType.fromWire(
        asString(json['sessionType'], fallback: fallbackSessionType),
      ),
      token: asString(json['token']),
      msgId: asInt(json['msgId']),
      kind: MessageKind.fromWire(typeName),
      typeName: typeName,
      content: asString(
        json['content'],
        fallback: asString(json['msgContent']),
      ),
      createdTime: asInt(
        json['createdTime'],
        fallback: asInt(json['createdDate']),
      ),
      status: asString(json['status']),
      statusOperator: asString(json['statusOperator']),
      extend: asString(json['extend']),
      sendTime: asInt(json['sendTime']),
      flag: asInt(json['flag']),
      read: asBool(json['read'], fallback: asBool(json['isRead'])),
      quote: asString(json['quote']),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'fromId': fromId,
      'sessionId': sessionId,
      'toId': toId,
      'sessionType': sessionType.wireName,
      'token': token,
      'msgId': msgId,
      'type': typeName,
      'content': content,
      'createdTime': createdTime,
      'status': status,
      'statusOperator': statusOperator,
      'extend': extend,
      'sendTime': sendTime,
      'flag': flag,
      'read': read,
      'quote': quote,
    };
  }
}

class ChatMessageQuote {
  const ChatMessageQuote({
    required this.msgId,
    required this.type,
    required this.fromId,
    required this.content,
  });

  factory ChatMessageQuote.fromMessage(ChatMessage message) {
    return ChatMessageQuote(
      msgId: message.msgId,
      type: message.typeName,
      fromId: message.fromId.toString(),
      content: message.content,
    );
  }

  factory ChatMessageQuote.fromJson(Map<String, Object?> json) {
    return ChatMessageQuote(
      msgId: asInt(json['msgId']),
      type: asString(json['type']),
      fromId: asString(json['fromId']),
      content: asString(json['content']),
    );
  }

  final int msgId;
  final String type;
  final String fromId;
  final String content;

  MessageKind get kind => MessageKind.fromWire(type);

  ChatMessagePayload get payload {
    return ChatMessagePayload.from(kind: kind, content: content);
  }

  String encode() => jsonEncode(toJson());

  Map<String, Object?> toJson() {
    return {'msgId': msgId, 'type': type, 'fromId': fromId, 'content': content};
  }

  static ChatMessageQuote? tryParse(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map) return null;
      return ChatMessageQuote.fromJson(
        decoded.map((key, value) => MapEntry(key.toString(), value as Object?)),
      );
    } catch (_) {
      return null;
    }
  }
}

class ChatMessageSendRequest {
  const ChatMessageSendRequest._({
    required this.sessionType,
    required this.msgType,
    required this.msgContent,
    required this.token,
    required this.createTime,
    required this.msgId,
    required this.resourceId,
    required this.retry,
    this.quote,
  });

  factory ChatMessageSendRequest.text({
    required SessionRef session,
    required String content,
    required String token,
    required int createTime,
    String? quote,
  }) {
    return ChatMessageSendRequest._(
      sessionType: session.type.sendCode,
      msgType: session.type == SessionType.group
          ? MessageKind.groupText.wireName
          : MessageKind.singleText.wireName,
      msgContent: content,
      token: token,
      createTime: createTime,
      msgId: 0,
      resourceId: '',
      retry: false,
      quote: quote,
    );
  }

  factory ChatMessageSendRequest.image({
    required SessionRef session,
    required String serverUrl,
    required int width,
    required int height,
    required String token,
    required int createTime,
    String localUrl = '',
  }) {
    final content = ImageMessageContent(
      localUrl: localUrl,
      serverUrl: serverUrl,
      width: width,
      height: height,
    );
    return ChatMessageSendRequest._(
      sessionType: session.type.sendCode,
      msgType: session.type == SessionType.group
          ? MessageKind.groupImage.wireName
          : MessageKind.singleImage.wireName,
      msgContent: content.encode(),
      token: token,
      createTime: createTime,
      msgId: 0,
      resourceId: '',
      retry: false,
    );
  }

  factory ChatMessageSendRequest.video({
    required SessionRef session,
    required String serverUrl,
    required int fileSize,
    required String token,
    required int createTime,
    String localUrl = '',
    String thumbPath = '',
    String thumbServerPath = '',
  }) {
    final content = VideoMessageContent(
      thumbPath: thumbPath,
      thumbServerPath: thumbServerPath,
      localUrl: localUrl,
      serverUrl: serverUrl,
      fileSize: fileSize,
      filePath: localUrl,
    );
    return ChatMessageSendRequest._(
      sessionType: session.type.sendCode,
      msgType: session.type == SessionType.group
          ? MessageKind.groupVideo.wireName
          : MessageKind.singleVideo.wireName,
      msgContent: content.encode(),
      token: token,
      createTime: createTime,
      msgId: 0,
      resourceId: '',
      retry: false,
    );
  }

  factory ChatMessageSendRequest.note({
    required SessionRef session,
    required String serverUrl,
    required int width,
    required int height,
    required int noteId,
    required String token,
    required int createTime,
    String localUrl = '',
    bool shared = true,
  }) {
    final content = NoteMessageContent(
      localUrl: localUrl,
      serverUrl: serverUrl,
      width: width,
      height: height,
      noteId: noteId,
      shared: shared,
    );
    return ChatMessageSendRequest._(
      sessionType: session.type.sendCode,
      msgType: session.type == SessionType.group
          ? MessageKind.groupNote.wireName
          : MessageKind.singleNote.wireName,
      msgContent: content.encode(),
      token: token,
      createTime: createTime,
      msgId: 0,
      resourceId: '',
      retry: false,
    );
  }

  final int sessionType;
  final String msgType;
  final String msgContent;
  final String token;
  final int createTime;
  final int msgId;
  final String resourceId;
  final bool retry;
  final String? quote;

  Map<String, Object?> toJson() {
    final json = <String, Object?>{
      'createTime': createTime,
      'msgContent': msgContent,
      'msgId': msgId,
      'msgType': msgType,
      'resourceId': resourceId,
      'retry': retry,
      'sessionType': sessionType,
      'token': token,
    };
    final quoteText = quote?.trim();
    if (quoteText != null && quoteText.isNotEmpty) {
      json['quote'] = quoteText;
    }
    return json;
  }
}

class ImageMessageContent {
  const ImageMessageContent({
    required this.serverUrl,
    required this.width,
    required this.height,
    this.localUrl = '',
    this.success = true,
    this.filePath = '',
    this.msgIds = '',
  });

  final String localUrl;
  final String serverUrl;
  final int width;
  final int height;
  final bool success;
  final String filePath;
  final String msgIds;

  String encode() => jsonEncode(toJson());

  Map<String, Object?> toJson() {
    return {
      'localimg_url': localUrl,
      'serverimg_url': serverUrl,
      'img_width': width < 0 ? 0 : width,
      'img_height': height < 0 ? 0 : height,
      'success': success,
      'filePath': filePath,
      'msgIds': msgIds,
    };
  }
}

class VoiceMessageContent {
  const VoiceMessageContent({
    this.localPath = '',
    this.serverPath = '',
    this.lengthSeconds = 0,
    this.hasRead = 0,
    this.audioText = '',
    this.showText = false,
  });

  final String localPath;
  final String serverPath;
  final int lengthSeconds;
  final int hasRead;
  final String audioText;
  final bool showText;

  String get playbackPath {
    final server = serverPath.trim();
    if (server.isNotEmpty) return server;
    return localPath.trim();
  }

  String encode() => jsonEncode(toJson());

  Map<String, Object?> toJson() {
    return {
      'localpath': localPath,
      'serverpath': serverPath,
      'voicelength': lengthSeconds < 0 ? 0 : lengthSeconds,
      'hasread': hasRead,
      'audioText': audioText,
      'showText': showText,
    };
  }

  factory VoiceMessageContent.fromJson(Map<String, Object?> json) {
    return VoiceMessageContent(
      localPath: ChatMessagePayload._firstString(json, const [
        'localpath',
        'localPath',
      ]),
      serverPath: ChatMessagePayload._firstString(json, const [
        'serverpath',
        'serverPath',
        'url',
        'fileUrl',
      ]),
      lengthSeconds: ChatMessagePayload._firstInt(json, const [
        'voicelength',
        'voiceLength',
        'duration',
        'timeLength',
      ]),
      hasRead: ChatMessagePayload._firstInt(json, const ['hasread', 'hasRead']),
      audioText: asString(json['audioText']),
      showText: asBool(json['showText']),
    );
  }
}

class VideoMessageContent {
  const VideoMessageContent({
    this.thumbPath = '',
    this.thumbServerPath = '',
    this.localUrl = '',
    this.serverUrl = '',
    this.fileSize = 0,
    this.filePath = '',
    this.msgIds = '',
    this.success = true,
  });

  final String thumbPath;
  final String thumbServerPath;
  final String localUrl;
  final String serverUrl;
  final int fileSize;
  final String filePath;
  final String msgIds;
  final bool success;

  String get playbackUrl {
    final server = serverUrl.trim();
    if (server.isNotEmpty) return server;
    return localUrl.trim();
  }

  String get thumbnailUrl {
    final server = thumbServerPath.trim();
    if (server.isNotEmpty) return server;
    return thumbPath.trim();
  }

  String encode() => jsonEncode(toJson());

  Map<String, Object?> toJson() {
    return {
      'thumbPath': thumbPath,
      'thumbServerPath': thumbServerPath,
      'localUrl': localUrl,
      'serverUrl': serverUrl,
      'fileSize': fileSize < 0 ? 0 : fileSize,
      'filePath': filePath,
      'msgIds': msgIds,
      'success': success,
    };
  }

  factory VideoMessageContent.fromJson(Map<String, Object?> json) {
    return VideoMessageContent(
      thumbPath: ChatMessagePayload._firstString(json, const [
        'thumbPath',
        'thumb_path',
        'thumbnailPath',
      ]),
      thumbServerPath: ChatMessagePayload._firstString(json, const [
        'thumbServerPath',
        'thumb_server_path',
        'thumbUrl',
        'thumbnailUrl',
        'coverUrl',
      ]),
      localUrl: ChatMessagePayload._firstString(json, const [
        'localUrl',
        'local_url',
        'localPath',
      ]),
      serverUrl: ChatMessagePayload._firstString(json, const [
        'serverUrl',
        'server_url',
        'videoUrl',
        'fileUrl',
        'url',
      ]),
      fileSize: ChatMessagePayload._firstInt(json, const [
        'fileSize',
        'file_size',
        'videoFileLength',
        'size',
      ]),
      filePath: asString(json['filePath']),
      msgIds: asString(json['msgIds']),
      success: asBool(json['success'], fallback: true),
    );
  }
}

class NoteMessageContent {
  const NoteMessageContent({
    required this.serverUrl,
    required this.width,
    required this.height,
    required this.noteId,
    this.localUrl = '',
    this.shared = true,
    this.success = true,
    this.filePath = '',
    this.msgIds = '',
    this.strokesJson = '',
    this.strokesUrl = '',
  });

  final String localUrl;
  final String serverUrl;
  final int width;
  final int height;
  final int noteId;
  final bool shared;
  final bool success;
  final String filePath;
  final String msgIds;
  final String strokesJson;
  final String strokesUrl;

  String get previewUrl {
    final server = serverUrl.trim();
    if (server.isNotEmpty) return server;
    return localUrl.trim();
  }

  String encode() => jsonEncode(toJson());

  Map<String, Object?> toJson() {
    final json = <String, Object?>{
      'localimg_url': localUrl,
      'serverimg_url': serverUrl,
      'img_width': width < 0 ? 0 : width,
      'img_height': height < 0 ? 0 : height,
      'noteId': noteId,
      'shared': shared,
      'success': success,
      'filePath': filePath,
      'msgIds': msgIds,
    };
    return json;
  }

  factory NoteMessageContent.fromJson(Map<String, Object?> json) {
    final serverUrl = ChatMessagePayload._firstString(json, const [
      'serverimg_url',
      'serverimgUrl',
    ]);
    final localUrl = ChatMessagePayload._firstString(json, const [
      'localimg_url',
      'localimgUrl',
    ]);
    return NoteMessageContent(
      localUrl: localUrl,
      serverUrl: serverUrl,
      width: ChatMessagePayload._firstInt(json, const [
        'img_width',
        'imgWidth',
      ]),
      height: ChatMessagePayload._firstInt(json, const [
        'img_height',
        'imgHeight',
      ]),
      noteId: ChatMessagePayload._firstInt(json, const ['noteId', 'note_id']),
      shared: asBool(json['shared'], fallback: true),
      success: asBool(json['success'], fallback: true),
      filePath: asString(json['filePath']),
      msgIds: asString(json['msgIds']),
      strokesJson: ChatMessagePayload._firstString(json, const [
        'strokes',
        'strokesJson',
        'handWriting',
        'handwriting',
      ]),
      strokesUrl: ChatMessagePayload._firstString(json, const [
        'strokesUrl',
        'strokes_url',
        'handUrl',
        'url',
      ]),
    );
  }
}

enum ChatMessagePayloadType {
  empty,
  text,
  image,
  audio,
  video,
  note,
  file,
  json,
}

class ChatMessagePayload {
  const ChatMessagePayload({
    required this.type,
    required this.text,
    this.url = '',
    this.width = 0,
    this.height = 0,
    this.audioLengthSeconds = 0,
    this.audioText = '',
    this.showAudioText = false,
    this.hasRead = 0,
    this.thumbnailUrl = '',
    this.fileSizeBytes = 0,
    this.fileName = '',
    this.fileDescription = '',
    this.suffix = '',
    this.businessId = '',
    this.noteId = 0,
    this.noteShared = true,
    this.noteStrokesJson = '',
    this.noteStrokesUrl = '',
    this.raw = '',
  });

  final ChatMessagePayloadType type;
  final String text;
  final String url;
  final int width;
  final int height;
  final int audioLengthSeconds;
  final String audioText;
  final bool showAudioText;
  final int hasRead;
  final String thumbnailUrl;
  final int fileSizeBytes;
  final String fileName;
  final String fileDescription;
  final String suffix;
  final String businessId;
  final int noteId;
  final bool noteShared;
  final String noteStrokesJson;
  final String noteStrokesUrl;
  final String raw;

  bool get hasUrl => url.trim().isNotEmpty;

  factory ChatMessagePayload.from({
    required MessageKind kind,
    required String content,
  }) {
    final trimmed = content.trim();
    if (trimmed.isEmpty) {
      return const ChatMessagePayload(
        type: ChatMessagePayloadType.empty,
        text: '[空消息]',
      );
    }

    if (kind.isText) {
      return ChatMessagePayload(
        type: ChatMessagePayloadType.text,
        text: content,
      );
    }
    if (kind.isImage) {
      return _parseImagePayload(trimmed);
    }
    if (kind.isAudio) {
      return _parseAudioPayload(trimmed);
    }
    if (kind.isVideo) {
      return _parseVideoPayload(trimmed);
    }
    if (kind.isNote) {
      return _parseNotePayload(trimmed);
    }
    if (kind.isFile || kind.isResource) {
      return _parseFilePayload(trimmed);
    }

    final object = _decodeObject(trimmed);
    if (object != null) {
      if (asString(object['shareType']).toUpperCase() == 'FILE') {
        return _parseFilePayload(trimmed);
      }
      return ChatMessagePayload(
        type: ChatMessagePayloadType.json,
        text: _summarizeJson(object, fallback: trimmed),
        raw: trimmed,
      );
    }

    return ChatMessagePayload(type: ChatMessagePayloadType.text, text: content);
  }

  static ChatMessagePayload _parseAudioPayload(String content) {
    final object = _decodeObject(content);
    if (object == null) {
      final url = _looksLikeUrl(content) ? content : '';
      return ChatMessagePayload(
        type: ChatMessagePayloadType.audio,
        text: _audioSummary(0),
        url: url,
        raw: content,
      );
    }

    final voice = VoiceMessageContent.fromJson(object);
    return ChatMessagePayload(
      type: ChatMessagePayloadType.audio,
      text: _audioSummary(voice.lengthSeconds),
      url: voice.playbackPath,
      audioLengthSeconds: voice.lengthSeconds,
      audioText: voice.audioText,
      showAudioText: voice.showText,
      hasRead: voice.hasRead,
      raw: content,
    );
  }

  static ChatMessagePayload _parseImagePayload(String content) {
    final object = _decodeObject(content);
    if (object == null) {
      final url = _looksLikeUrl(content) ? content : '';
      return ChatMessagePayload(
        type: ChatMessagePayloadType.image,
        text: url.isEmpty ? content : '[图片]',
        url: url,
        raw: content,
      );
    }

    final serverUrl = _firstString(object, const [
      'serverimg_url',
      'serverimgUrl',
    ]);
    final localUrl = _firstString(object, const [
      'localimg_url',
      'localimgUrl',
    ]);
    final url = serverUrl.isNotEmpty ? serverUrl : localUrl;
    return ChatMessagePayload(
      type: ChatMessagePayloadType.image,
      text: '[图片]',
      url: url,
      width: _firstInt(object, const ['img_width', 'imgWidth']),
      height: _firstInt(object, const ['img_height', 'imgHeight']),
      raw: content,
    );
  }

  static ChatMessagePayload _parseVideoPayload(String content) {
    final object = _decodeObject(content);
    if (object == null) {
      final url = _looksLikeUrl(content) ? content : '';
      return ChatMessagePayload(
        type: ChatMessagePayloadType.video,
        text: url.isEmpty ? content : '[视频]',
        url: url,
        raw: content,
      );
    }

    final video = VideoMessageContent.fromJson(object);
    return ChatMessagePayload(
      type: ChatMessagePayloadType.video,
      text: '[视频]',
      url: video.playbackUrl,
      thumbnailUrl: video.thumbnailUrl,
      fileSizeBytes: video.fileSize,
      raw: content,
    );
  }

  static ChatMessagePayload _parseNotePayload(String content) {
    final object = _decodeObject(content);
    if (object == null) {
      final url = _looksLikeUrl(content) ? content : '';
      return ChatMessagePayload(
        type: ChatMessagePayloadType.note,
        text: url.isEmpty ? content : '[笔记]',
        url: url,
        raw: content,
      );
    }

    final note = NoteMessageContent.fromJson(object);
    return ChatMessagePayload(
      type: ChatMessagePayloadType.note,
      text: '[笔记]',
      url: note.previewUrl,
      width: note.width,
      height: note.height,
      noteId: note.noteId,
      noteShared: note.shared,
      noteStrokesJson: note.strokesJson,
      noteStrokesUrl: note.strokesUrl,
      raw: content,
    );
  }

  static ChatMessagePayload _parseFilePayload(String content) {
    final root = _decodeObject(content);
    var fileObject = root;
    if (root != null && asString(root['shareType']).toUpperCase() == 'FILE') {
      fileObject = _decodeObject(asString(root['content'])) ?? root;
    }

    if (fileObject == null) {
      return ChatMessagePayload(
        type: ChatMessagePayloadType.file,
        text: content,
        raw: content,
      );
    }

    final fileName = _firstString(fileObject, const ['fileName', 'name']);
    final description = _firstString(fileObject, const [
      'fileDesc',
      'fileSecDesc',
      'description',
    ]);
    final businessId = asString(fileObject['businessId']);
    final suffix = _firstString(fileObject, const ['suffix', 'extension']);
    final url = _firstString(fileObject, const ['url', 'fileUrl', 'dataUri']);
    final title = fileName.isNotEmpty
        ? fileName
        : businessId.isNotEmpty
        ? businessId
        : _summarizeJson(fileObject, fallback: content);

    return ChatMessagePayload(
      type: ChatMessagePayloadType.file,
      text: title,
      url: url,
      fileName: fileName,
      fileDescription: description,
      suffix: suffix,
      businessId: businessId,
      raw: content,
    );
  }

  static Map<String, Object?>? _decodeObject(String text) {
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map) return null;
      return decoded.map(
        (key, value) => MapEntry(key.toString(), value as Object?),
      );
    } catch (_) {
      return null;
    }
  }

  static String _firstString(Map<String, Object?> object, List<String> keys) {
    for (final key in keys) {
      final value = asString(object[key]).trim();
      if (value.isNotEmpty) return value;
    }
    return '';
  }

  static int _firstInt(Map<String, Object?> object, List<String> keys) {
    for (final key in keys) {
      final value = asInt(object[key]);
      if (value != 0) return value;
    }
    return 0;
  }

  static String _summarizeJson(
    Map<String, Object?> object, {
    required String fallback,
  }) {
    final title = _firstString(object, const ['title', 'name', 'content']);
    if (title.isNotEmpty) return title;
    return fallback;
  }

  static bool _looksLikeUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  static String _audioSummary(int seconds) {
    return seconds > 0 ? '[语音] $seconds”' : '[语音]';
  }
}

class ChatThread {
  const ChatThread({
    required this.session,
    required this.title,
    required this.subtitle,
    required this.avatarUrl,
    required this.membersCount,
    this.latestMessage,
    this.lastActivityTime = 0,
    this.pinned = false,
    this.muted = false,
    this.unreadCount = 0,
  });

  final SessionRef session;
  final String title;
  final String subtitle;
  final String avatarUrl;
  final int membersCount;
  final ChatMessage? latestMessage;
  final int lastActivityTime;
  final bool pinned;
  final bool muted;
  final int unreadCount;

  bool get isGroup => session.type == SessionType.group;

  bool get hasUnread => unreadCount > 0;

  String get preview {
    final latest = latestMessage;
    if (latest == null) return subtitle;
    if (latest.isRevoked) return '一条消息已撤回';
    final text = latest.payload.text.trim();
    if (text.isEmpty) return subtitle;
    return text;
  }

  ChatThread copyWith({
    String? title,
    int? membersCount,
    ChatMessage? latestMessage,
    int? lastActivityTime,
    bool? pinned,
    bool? muted,
    int? unreadCount,
  }) {
    return ChatThread(
      session: session,
      title: title ?? this.title,
      subtitle: subtitle,
      avatarUrl: avatarUrl,
      membersCount: membersCount ?? this.membersCount,
      latestMessage: latestMessage ?? this.latestMessage,
      lastActivityTime: lastActivityTime ?? this.lastActivityTime,
      pinned: pinned ?? this.pinned,
      muted: muted ?? this.muted,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }

  factory ChatThread.fromJson(Map<String, Object?> json) {
    final latestJson = json['latestMessage'];
    return ChatThread(
      session: SessionRef.fromJson(asObject(json['session'])),
      title: asString(json['title']),
      subtitle: asString(json['subtitle']),
      avatarUrl: asString(json['avatarUrl']),
      membersCount: asInt(json['membersCount']),
      latestMessage: latestJson == null
          ? null
          : ChatMessage.fromJson(asObject(latestJson)),
      lastActivityTime: asInt(json['lastActivityTime']),
      pinned: asBool(json['pinned']),
      muted: asBool(json['muted']),
      unreadCount: asInt(json['unreadCount']),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'session': session.toJson(),
      'title': title,
      'subtitle': subtitle,
      'avatarUrl': avatarUrl,
      'membersCount': membersCount,
      'latestMessage': latestMessage?.toJson(),
      'lastActivityTime': lastActivityTime,
      'pinned': pinned,
      'muted': muted,
      'unreadCount': unreadCount,
    };
  }
}
