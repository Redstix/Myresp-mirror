import 'json_utils.dart';
import 'models.dart';

const chatGroupMenuType = 'TMP';
const noticeGroupMenuType = 'NOTICE';
const defaultCreateGroupType = 3;
const groupTypeTagKey = 'groupType';

class ContactSearchResponse {
  const ContactSearchResponse({
    required this.content,
    required this.hasNext,
    required this.number,
    required this.numberOfElements,
    required this.totalElements,
  });

  final List<ContactSearchResult> content;
  final bool hasNext;
  final int number;
  final int numberOfElements;
  final int totalElements;

  factory ContactSearchResponse.fromJson(Map<String, Object?> json) {
    return ContactSearchResponse(
      content: asList(
        json['content'],
        (item) => ContactSearchResult.fromJson(asObject(item)),
      ),
      hasNext: asBool(json['hasNext']),
      number: asInt(json['number']),
      numberOfElements: asInt(json['numberOfElements']),
      totalElements: asInt(json['totalElements']),
    );
  }
}

class ContactSearchResult {
  const ContactSearchResult({
    required this.id,
    required this.name,
    required this.column1,
    required this.column2,
    required this.column3,
    required this.roles,
  });

  final int id;
  final String name;
  final String column1;
  final String column2;
  final String column3;
  final List<String> roles;

  String get displayName => name.isEmpty ? '用户 $id' : name;

  List<String> get details {
    return [
      if (column1.trim().isNotEmpty) column1.trim(),
      if (column2.trim().isNotEmpty) column2.trim(),
      if (column3.trim().isNotEmpty) column3.trim(),
      if (roles.isNotEmpty) roles.join(', '),
    ];
  }

  factory ContactSearchResult.fromJson(Map<String, Object?> json) {
    return ContactSearchResult(
      id: asInt(json['id']),
      name: asString(json['name']),
      column1: asString(json['column1']),
      column2: asString(json['column2']),
      column3: asString(json['column3']),
      roles: asList(json['roles'], (item) => asString(item)),
    );
  }
}

enum FriendRequestStatus {
  pending(0, '待处理'),
  verified(1, '已通过'),
  refused(2, '已拒绝'),
  expired(3, '已过期'),
  unknown(-1, '未知');

  const FriendRequestStatus(this.code, this.label);

  final int code;
  final String label;

  static FriendRequestStatus fromCode(int code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return unknown;
  }
}

class FriendRequestListResponse {
  const FriendRequestListResponse({
    required this.currentTime,
    required this.requests,
  });

  final int currentTime;
  final List<FriendRequestEntry> requests;

  factory FriendRequestListResponse.fromJson(Map<String, Object?> json) {
    return FriendRequestListResponse(
      currentTime: asInt(json['currentTime']),
      requests: asList(
        json['requests'],
        (item) => FriendRequestEntry.fromJson(asObject(item)),
      ),
    );
  }
}

class FriendRequestEntry {
  const FriendRequestEntry({
    required this.combinedId,
    required this.id,
    required this.sourceId,
    required this.sourceName,
    required this.targetId,
    required this.targetName,
    required this.createdDate,
    required this.statusCode,
    required this.msg,
    required this.success,
    required this.deleted,
    required this.read,
  });

  final String combinedId;
  final String id;
  final int sourceId;
  final String sourceName;
  final int targetId;
  final String targetName;
  final int createdDate;
  final int statusCode;
  final String msg;
  final bool success;
  final bool deleted;
  final bool read;

  FriendRequestStatus get status => FriendRequestStatus.fromCode(statusCode);

  bool get isPending => status == FriendRequestStatus.pending && !deleted;

  bool canAgree(int currentUserId) {
    return isPending && targetId == currentUserId && id.trim().isNotEmpty;
  }

  bool involvesUser(int userId) => sourceId == userId || targetId == userId;

  String displayNameFor(int currentUserId) {
    if (sourceId == currentUserId) {
      return targetName.isNotEmpty ? targetName : '用户 $targetId';
    }
    return sourceName.isNotEmpty ? sourceName : '用户 $sourceId';
  }

  String directionLabelFor(int currentUserId) {
    if (sourceId == currentUserId) return '我发起的申请';
    if (targetId == currentUserId) return '请求添加你为好友';
    return '好友申请';
  }

  FriendRequestEntry copyWith({
    String? combinedId,
    String? id,
    int? sourceId,
    String? sourceName,
    int? targetId,
    String? targetName,
    int? createdDate,
    int? statusCode,
    String? msg,
    bool? success,
    bool? deleted,
    bool? read,
  }) {
    return FriendRequestEntry(
      combinedId: combinedId ?? this.combinedId,
      id: id ?? this.id,
      sourceId: sourceId ?? this.sourceId,
      sourceName: sourceName ?? this.sourceName,
      targetId: targetId ?? this.targetId,
      targetName: targetName ?? this.targetName,
      createdDate: createdDate ?? this.createdDate,
      statusCode: statusCode ?? this.statusCode,
      msg: msg ?? this.msg,
      success: success ?? this.success,
      deleted: deleted ?? this.deleted,
      read: read ?? this.read,
    );
  }

  factory FriendRequestEntry.fromJson(Map<String, Object?> json) {
    return FriendRequestEntry(
      combinedId: asString(json['combinedId']),
      id: asString(json['id']),
      sourceId: asInt(json['sourceId']),
      sourceName: asString(json['sourceName']),
      targetId: asInt(json['targetId']),
      targetName: asString(json['targetName']),
      createdDate: asInt(json['createdDate']),
      statusCode: asInt(
        json['status'],
        fallback: FriendRequestStatus.unknown.code,
      ),
      msg: asString(json['msg']),
      success: asBool(json['success']),
      deleted: asBool(json['deleted']),
      read: asBool(json['read']),
    );
  }
}

class CreateGroupResult {
  const CreateGroupResult({
    required this.id,
    required this.name,
    required this.avatar,
    required this.creator,
    required this.createAt,
    required this.tags,
  });

  final int id;
  final String name;
  final String avatar;
  final int creator;
  final int createAt;
  final List<GroupTag> tags;

  GroupInfo toGroupInfo({
    required String type,
    required Iterable<int> memberIds,
  }) {
    final members = memberIds
        .where((id) => id > 0)
        .toSet()
        .map(
          (id) => GroupMember(
            userId: id,
            joinTime: createAt,
            leaveTime: 0,
            status: 'OK',
          ),
        )
        .toList(growable: false);
    return GroupInfo(
      id: id,
      type: type,
      name: name,
      creator: creator,
      tags: tags,
      members: members,
    );
  }

  factory CreateGroupResult.fromJson(Map<String, Object?> json) {
    return CreateGroupResult(
      id: asInt(json['id']),
      name: asString(json['name']),
      avatar: asString(json['avatar']),
      creator: asInt(json['creator']),
      createAt: asInt(json['createAt']),
      tags: asList(json['tags'], (item) => GroupTag.fromJson(asObject(item))),
    );
  }
}
