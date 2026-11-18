import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../core/app_logger.dart';
import '../core/auth_session.dart';
import '../core/xy_constants.dart';
import '../core/xy_exception.dart';
import '../core/xy_headers.dart';
import '../core/xy_signer.dart';
import 'contact_tools_models.dart';
import 'json_utils.dart';
import 'message_forwarding.dart';
import 'models.dart';
import 'note_message.dart';
import 'read_receipts.dart';
import 'upload_file_source.dart';

class XYApiClient {
  XYApiClient({
    required this.session,
    http.Client? httpClient,
    this.timeout = XYConstants.requestTimeout,
    this.uploadTimeout = XYConstants.uploadTimeout,
    DateTime Function()? now,
  }) : _httpClient = httpClient ?? http.Client(),
       _now = now ?? DateTime.now;

  final AuthSession session;
  final Duration timeout;
  final Duration uploadTimeout;
  final http.Client _httpClient;
  final DateTime Function() _now;

  Future<ContactsResponse> getContacts() async {
    final json = await _getObject('/api/v2/users/${session.userId}/contacts/');
    return ContactsResponse.fromJson(json);
  }

  Future<UserInfo> getUser() async {
    final contacts = await getContacts();
    final self = contacts.self;
    if (self == null) {
      throw const XYApiException('联系人响应中缺少当前用户信息');
    }
    return self;
  }

  Future<GroupsResponse> getGroups() async {
    final json = await _postObject(
      '/api/v1/users/${session.userId}/groups/info',
      {'all': true},
    );
    return GroupsResponse.fromJson(json);
  }

  Future<List<ContactProfile>> getSpecificContacts(
    Iterable<int> userIds,
  ) async {
    final ids = userIds.where((id) => id > 0).toSet().toList(growable: false);
    if (ids.isEmpty) return const [];

    final value = await _postJson(
      '/api/v1/users/${session.userId}/contacts/specific',
      {'userIds': _specificContactIds(ids)},
    );
    if (value is! List) {
      throw const XYApiException('指定联系人响应格式不正确');
    }
    return value
        .map((item) => ContactProfile.fromJson(asObject(item)))
        .where((profile) => profile.userId > 0)
        .toList(growable: false);
  }

  Future<List<TeacherInfo>> getTeachers(int schoolId) async {
    final value = await _getJson('/api/v1/schools/$schoolId/teachers');
    if (value is! List) {
      throw const XYApiException('教师列表响应格式不正确');
    }
    return value
        .map((item) => TeacherInfo.fromJson(asObject(item)))
        .toList(growable: false);
  }

  Future<void> registerPushClient({
    required String clientId,
    required String deviceId,
  }) async {
    final trimmedClientId = clientId.trim();
    if (trimmedClientId.isEmpty) return;
    await _postJson('/api/v1/users/${session.userId}/clients/', {
      'appId': XYConstants.appId,
      'clientId': trimmedClientId,
      'deviceId': deviceId.trim(),
      'providerId': XYConstants.pushProviderId,
    });
  }

  Future<ContactSearchResponse> searchContacts(
    String keywords, {
    int page = 0,
    int size = 10,
  }) async {
    final query = keywords.trim();
    if (query.isEmpty) {
      throw const XYApiException('搜索关键词不能为空');
    }
    final json = await _getObject(
      '/api/v1/users/search',
      query: {
        'keywords': query,
        'page': page.toString(),
        'size': size.toString(),
      },
    );
    return ContactSearchResponse.fromJson(json);
  }

  Future<List<FriendRequestEntry>> sendFriendRequest(int friendId) async {
    _requirePositiveId(friendId, '好友 ID 无效');
    final value = await _postJson(
      '/api/v1/users/${session.userId}/friends/requests/',
      {
        'friendIds': [friendId],
      },
    );
    if (value is! List) {
      throw const XYApiException('好友申请响应格式不正确');
    }
    return value
        .map((item) => FriendRequestEntry.fromJson(asObject(item)))
        .toList(growable: false);
  }

  Future<FriendRequestListResponse> getFriendRequests({
    int lastTime = -1,
    bool isAll = true,
  }) async {
    final json = await _getObject(
      '/api/v1/users/${session.userId}/friends/requests/',
      query: {
        'lastTime': lastTime.toString(),
        'userId': session.userId.toString(),
        'isAll': isAll.toString(),
      },
    );
    return FriendRequestListResponse.fromJson(json);
  }

  Future<FriendRequestEntry> agreeFriendRequest(String requestId) async {
    final id = requestId.trim();
    if (id.isEmpty) {
      throw const XYApiException('好友申请 ID 不能为空');
    }
    final value = await _requestJson(
      'PUT',
      '/api/v1/users/${session.userId}/friends/requests/$id/agree',
    );
    return FriendRequestEntry.fromJson(asObject(value));
  }

  Future<CreateGroupResult> createChatGroup({
    required String name,
    required String type,
    required int groupType,
    required Iterable<int> memberIds,
  }) async {
    final trimmed = name.trim();
    final members = memberIds.where((id) => id > 0).toSet().toList();
    if (trimmed.isEmpty) {
      throw const XYApiException('群聊名称不能为空');
    }
    if (members.length < 2) {
      throw const XYApiException('群聊至少需要 2 名成员');
    }

    final json = await _postObject('/api/v1/users/${session.userId}/groups/', {
      'type': type,
      'name': trimmed,
      'creator': session.userId,
      'members': members,
      'tags': [
        {'key': groupTypeTagKey, 'value': groupType.toString()},
      ],
    });
    return CreateGroupResult.fromJson(json);
  }

  Future<void> updateChatGroup({
    required int groupId,
    required String name,
    Iterable<int> joinedMemberIds = const [],
    Iterable<int> removedMemberIds = const [],
  }) async {
    _requirePositiveId(groupId, '群聊 ID 无效');
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw const XYApiException('群聊名称不能为空');
    }
    final joined = joinedMemberIds.where((id) => id > 0).toSet().toList();
    final removed = removedMemberIds.where((id) => id > 0).toSet().toList();
    joined.removeWhere(removed.contains);
    await _requestJson(
      'PATCH',
      '/api/v1/users/${session.userId}/groups/$groupId',
      payload: {
        'name': trimmedName,
        'joinedMembers': joined,
        'removedMembers': removed,
      },
    );
  }

  Future<void> deleteChatGroup(int groupId, {required bool sync}) async {
    _requirePositiveId(groupId, '群聊 ID 无效');
    await _requestJson(
      'DELETE',
      '/api/v1/users/${session.userId}/groups/$groupId',
      query: {'sync': sync.toString()},
    );
  }

  Future<void> quitChatGroup(int groupId) async {
    _requirePositiveId(groupId, '群聊 ID 无效');
    await _requestJson(
      'PUT',
      '/api/v1/users/${session.userId}/groups/$groupId/quit',
      payload: const {},
    );
  }

  Future<RecentSessionsResponse> getRecentSessions({int lastTime = -1}) async {
    final json = await _getObject(
      '/api/v2/users/${session.userId}/sessions/recent',
      query: {'lastTime': lastTime.toString()},
    );
    return RecentSessionsResponse.fromJson(json);
  }

  Future<UnreadMessagesResponse> getUnreadMessages({int version = -1}) async {
    final json = await _getObject(
      '/api/v2/users/${session.userId}/messages/unread',
      query: {'version': version.toString()},
    );
    return UnreadMessagesResponse.fromJson(json);
  }

  Future<List<ChatMessage>> getChatHistory(
    SessionRef chatSession, {
    int msgIdBegin = -1,
    int msgCount = 50,
  }) async {
    _requirePositiveId(chatSession.id, '会话 ID 无效');
    final value = await _getJson(
      '/api/v1/users/${session.userId}/sessions/${chatSession.id}/messages',
      query: {
        'sessionType': chatSession.type.wireName,
        'msgIdBegin': msgIdBegin.toString(),
        'msgCount': msgCount.toString(),
      },
    );
    if (value is! List) {
      throw const XYApiException('历史消息响应格式不正确');
    }
    return value
        .map(
          (item) => ChatMessage.fromJson(
            asObject(item),
            sessionFallback: chatSession,
          ),
        )
        .toList(growable: false);
  }

  Future<ChatMessage> sendMessage(
    SessionRef chatSession,
    ChatMessageSendRequest request, {
    Duration? timeout,
  }) async {
    _requirePositiveId(chatSession.id, '会话 ID 无效');
    final json = await _postObject(
      '/api/v1/users/${session.userId}/sessions/${chatSession.id}/messages/',
      request.toJson(),
      timeout: timeout,
    );
    return ChatMessage.fromJson(json, sessionFallback: chatSession);
  }

  Future<BatchForwardResponse> forwardMessages(
    BatchForwardRequest request,
  ) async {
    final value = await _postJson(
      '/api/v1/users/${session.userId}/forward',
      request.toJson(),
    );
    return BatchForwardResponse.fromJsonValue(value);
  }

  Future<SingleForwardResponse> forwardSingleMessage(
    SingleForwardRequest request,
  ) async {
    final value = await _postJson(
      '/api/v2/users/${session.userId}/forward/single',
      request.toJson(),
    );
    return SingleForwardResponse.fromJsonValue(value);
  }

  Future<void> revokeMessage(
    SessionRef chatSession,
    ChatMessage message, {
    String resourceId = '',
  }) async {
    _requirePositiveId(chatSession.id, '会话 ID 无效');
    _requirePositiveId(message.msgId, '消息 ID 无效');
    await _requestJson(
      'PATCH',
      '/api/v1/users/${session.userId}/sessions/${chatSession.id}/messages/${message.msgId}/revoke/${message.fromId}',
      query: {
        'sessionType': chatSession.type.wireName,
        'resourceId': resourceId,
      },
    );
  }

  Future<MessageReadStatus> checkMessageReadStatus(
    SessionRef chatSession, {
    Iterable<VoiceReadProbe> voiceMessages = const [],
  }) async {
    _requirePositiveId(chatSession.id, '会话 ID 无效');
    final json = await _postObject(
      '/api/v1/users/${session.userId}/sessions/${chatSession.id}/messages/status',
      {'messages': voiceMessages.map((message) => message.toJson()).toList()},
      query: {'sessionType': chatSession.type.wireName},
    );
    return MessageReadStatus.fromJson(json);
  }

  Future<void> confirmReadMessages(
    SessionRef chatSession, {
    required int maxMsgId,
  }) async {
    if (chatSession.id <= 0 || maxMsgId <= 0) return;
    await _requestJson(
      'PATCH',
      '/api/v1/users/${session.userId}/sessions/${chatSession.id}/messages/$maxMsgId/readAck',
      query: {'sessionType': chatSession.type.wireName},
      payload: const {},
    );
  }

  Future<int> setSessionPinned(SessionRef chatSession, bool pinned) async {
    _requirePositiveId(chatSession.id, '会话 ID 无效');
    final value = await _requestJson(
      pinned ? 'PATCH' : 'DELETE',
      '/api/v1/users/${session.userId}/sessions/${chatSession.id}/top',
      query: {'sessionType': chatSession.type.wireName},
    );
    final object = value is Map ? asObject(value) : const <String, Object?>{};
    return asInt(object['topSortTime']);
  }

  Future<void> setSessionMuted(SessionRef chatSession, bool muted) async {
    _requirePositiveId(chatSession.id, '会话 ID 无效');
    if (chatSession.type == SessionType.group) {
      await _requestJson(
        'PATCH',
        '/api/v1/users/${session.userId}/sessions/${chatSession.id}/notifications',
        query: {'muteNotifications': muted ? 'OPEN' : 'CLOSE'},
      );
      return;
    }

    if (muted) {
      await _postJson('/api/v1/users/${session.userId}/shields/', {
        'peerIds': [chatSession.id],
      });
    } else {
      await _requestJson(
        'PATCH',
        '/api/v1/users/${session.userId}/shields/cancel',
        payload: {
          'peerIds': [chatSession.id],
        },
      );
    }
  }

  Future<GroupMembersAcks> getGroupMembersAcks(SessionRef chatSession) async {
    if (chatSession.type != SessionType.group || chatSession.id <= 0) {
      throw const XYApiException('群聊会话 ID 无效');
    }
    final value = await _getJson(
      '/api/v1/${session.userId}/group/${chatSession.id}/acks',
    );
    return GroupMembersAcks.fromJsonValue(value);
  }

  Future<int> createNote(NoteCreateRequest request) async {
    final json = await _postObject(
      '/api/pub/v1/user/${session.userId}/note/add',
      request.toJson(),
    );
    final noteId = asInt(json['noteId']);
    if (noteId <= 0) {
      throw const XYApiException('创建笔记成功但响应缺少 noteId');
    }
    return noteId;
  }

  Future<NoteHistoryResponse> getNoteHistories(
    int noteId, {
    String peerId = '',
  }) async {
    _requirePositiveId(noteId, '笔记 ID 无效');
    final query = <String, String>{};
    final trimmedPeerId = peerId.trim();
    if (trimmedPeerId.isNotEmpty) {
      query['peerId'] = trimmedPeerId;
    }
    final json = await _getObject(
      '/api/pub/v1/user/${session.userId}/note/$noteId',
      query: query.isEmpty ? null : query,
    );
    return NoteHistoryResponse.fromJson(json);
  }

  Future<String> downloadText(String url) async {
    final bytes = await downloadBytes(url);
    return utf8.decode(bytes);
  }

  Future<List<int>> downloadBytes(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null ||
        uri.host.isEmpty ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      throw XYApiException('下载地址无效', uri: uri);
    }
    late final http.Response response;
    try {
      response = await _httpClient
          .get(
            uri,
            headers: XYHeaders.common(jwt: session.jwt, userId: session.userId),
          )
          .timeout(timeout);
    } on TimeoutException catch (error, stackTrace) {
      AppLogger.app(
        'Download text timed out uri=$uri timeout=${_formatDuration(timeout)}',
        error: error,
        stackTrace: stackTrace,
      );
      throw XYApiException('文件下载超时（${_formatDuration(timeout)}）', uri: uri);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw XYApiException(
        _errorBody(response.body),
        statusCode: response.statusCode,
        uri: uri,
      );
    }
    if (response.bodyBytes.isEmpty) {
      throw XYApiException('下载内容为空', uri: uri);
    }
    return response.bodyBytes;
  }

  Future<String> uploadFile({
    required String fileName,
    required List<int> bytes,
    String? folder,
    UploadProgressCallback? onProgress,
  }) {
    return uploadFileSource(
      uploadFileSourceFromBytes(fileName: fileName, bytes: bytes),
      folder: folder,
      onProgress: onProgress,
    );
  }

  Future<String> uploadFileSource(
    UploadFileSource source, {
    String? folder,
    UploadProgressCallback? onProgress,
  }) async {
    final sourceLength = await source.length();
    if (sourceLength <= 0) {
      throw const XYApiException('不能上传空文件');
    }

    final md5Upper = await source.md5Upper();
    final targetFolder = folder?.trim().isNotEmpty == true
        ? folder!.trim()
        : _defaultFolder();
    final uri = Uri.parse(
      '${XYConstants.filesBaseUrl}/XHFileServer/file/upload/'
      '${XYConstants.appId}/$md5Upper',
    );

    final request = http.MultipartRequest('POST', uri);
    request.headers.addAll(
      XYHeaders.common(
        jwt: session.jwt,
        userId: session.userId,
        contentType: null,
        extra: {'XueHai-MD5': md5Upper, 'Folder': targetFolder},
      ),
    );
    onProgress?.call(UploadProgress(sentBytes: 0, totalBytes: sourceLength));
    request.files.add(
      await source.toMultipartFile('files', onProgress: onProgress),
    );

    late final http.Response response;
    try {
      response = await _httpClient
          .send(request)
          .then(http.Response.fromStream)
          .timeout(uploadTimeout);
    } on TimeoutException catch (error, stackTrace) {
      AppLogger.media(
        'File upload timed out uri=$uri bytes=$sourceLength '
        'timeout=${_formatDuration(uploadTimeout)}',
        error: error,
        stackTrace: stackTrace,
      );
      throw XYApiException(
        '文件上传超时（${_formatDuration(uploadTimeout)}）',
        uri: uri,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw XYApiException(
        _errorBody(response.body),
        statusCode: response.statusCode,
        uri: uri,
      );
    }

    final json = asObject(jsonDecode(response.body));
    final status = asInt(json['status']);
    final message = asString(json['message']);
    if (status != 1000) {
      throw XYApiException('上传失败: status=$status $message', uri: uri);
    }
    final dto = asObject(json['uploadFileDTO']);
    final fileId = asString(dto['fileId']);
    if (fileId.isEmpty) {
      throw XYApiException('上传成功但响应缺少 fileId', uri: uri);
    }
    onProgress?.call(
      UploadProgress(sentBytes: sourceLength, totalBytes: sourceLength),
    );
    return fileId;
  }

  void close() => _httpClient.close();

  Future<Map<String, Object?>> _getObject(
    String path, {
    Map<String, String>? query,
  }) async {
    return asObject(await _getJson(path, query: query));
  }

  Future<Object?> _getJson(String path, {Map<String, String>? query}) async {
    final uri = _signedUri('GET', path, query: query);
    late final http.Response response;
    try {
      response = await _httpClient
          .get(
            uri,
            headers: XYHeaders.common(jwt: session.jwt, userId: session.userId),
          )
          .timeout(timeout);
    } on TimeoutException catch (error, stackTrace) {
      AppLogger.app(
        'GET request timed out uri=$uri timeout=${_formatDuration(timeout)}',
        error: error,
        stackTrace: stackTrace,
      );
      throw XYApiException('GET 请求超时（${_formatDuration(timeout)}）', uri: uri);
    }
    return _decodeResponse(response, uri);
  }

  Future<Map<String, Object?>> _postObject(
    String path,
    Map<String, Object?> payload, {
    Map<String, String>? query,
    Duration? timeout,
  }) async {
    return asObject(
      await _postJson(path, payload, query: query, timeout: timeout),
    );
  }

  Future<Object?> _postJson(
    String path,
    Map<String, Object?> payload, {
    Map<String, String>? query,
    Duration? timeout,
  }) async {
    return _requestJson(
      'POST',
      path,
      payload: payload,
      query: query,
      timeout: timeout,
    );
  }

  Future<Object?> _requestJson(
    String method,
    String path, {
    Map<String, Object?>? payload,
    Map<String, String>? query,
    Duration? timeout,
  }) async {
    final body = payload == null ? null : jsonEncode(payload);
    final uri = _signedUri(method, path, query: query, body: body);
    final request = http.Request(method, uri);
    request.headers.addAll(
      XYHeaders.common(
        jwt: session.jwt,
        userId: session.userId,
        contentType: body == null ? null : 'application/json; charset=utf-8',
      ),
    );
    if (body != null) {
      request.body = body;
    }
    final requestTimeout = timeout ?? this.timeout;
    late final http.Response response;
    try {
      response = await _httpClient
          .send(request)
          .then(http.Response.fromStream)
          .timeout(requestTimeout);
    } on TimeoutException catch (error, stackTrace) {
      AppLogger.app(
        '$method request timed out uri=$uri '
        'timeout=${_formatDuration(requestTimeout)}',
        error: error,
        stackTrace: stackTrace,
      );
      throw XYApiException(
        '$method 请求超时（${_formatDuration(requestTimeout)}）',
        uri: uri,
      );
    }
    return _decodeResponse(response, uri);
  }

  Object? _decodeResponse(http.Response response, Uri uri) {
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw XYApiException(
        _errorBody(response.body),
        statusCode: response.statusCode,
        uri: uri,
      );
    }
    try {
      final body = utf8.decode(response.bodyBytes).trim();
      if (body.isEmpty) return null;
      return jsonDecode(body);
    } catch (_) {
      throw XYApiException('响应不是有效 JSON', uri: uri);
    }
  }

  Uri _signedUri(
    String method,
    String path, {
    Map<String, String>? query,
    String? body,
  }) {
    final base = Uri.parse('${XYConstants.apiBaseUrl}$path');
    final uri = query == null ? base : base.replace(queryParameters: query);
    return XYSigner.signUri(
      method: method,
      uri: uri,
      jwt: session.jwt,
      key: XYConstants.v1Key,
      body: body,
    );
  }

  String _defaultFolder() {
    final now = _now();
    final date =
        '${now.year.toString().padLeft(4, '0')}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}';
    return 'arespunc/$date';
  }

  String _errorBody(String body) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return '服务端返回空响应';
    if (trimmed.length <= 500) return trimmed;
    return '${trimmed.substring(0, 500)}...';
  }

  String _formatDuration(Duration duration) {
    if (duration.inMinutes > 0 && duration.inSeconds % 60 == 0) {
      return '${duration.inMinutes}分钟';
    }
    if (duration.inSeconds > 0 && duration.inMilliseconds % 1000 == 0) {
      return '${duration.inSeconds}秒';
    }
    return '${duration.inMilliseconds}ms';
  }

  void _requirePositiveId(int value, String message) {
    if (value <= 0) {
      throw XYApiException(message);
    }
  }

  String _specificContactIds(List<int> ids) {
    return '${ids.map((id) => id.toString()).join(',')},';
  }
}
