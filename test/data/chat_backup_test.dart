import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/core/auth_session.dart';
import 'package:my_resp/data/chat_backup.dart';
import 'package:my_resp/data/local/app_database.dart';
import 'package:my_resp/data/local/chat_backup_store.dart';
import 'package:my_resp/data/local/home_cache_store.dart';
import 'package:my_resp/data/local/message_cache_store.dart';
import 'package:my_resp/data/models.dart';
import 'package:my_resp/data/session_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('exports and restores chat cache without credentials', () async {
    SharedPreferences.setMockInitialValues({});
    final sourceDb = AppDatabase(NativeDatabase.memory());
    final sourceSessionStore = SessionStore();
    final realJwt = _jwt({'uid': '7', 'did': 'device-7'});
    await sourceSessionStore.saveJwt(realJwt);
    await sourceSessionStore.updateCurrentAccountProfile(
      displayName: '张三',
      schoolName: '第一中学',
      avatarUrl: 'https://cdn.example.com/avatar.png',
    );
    await sourceSessionStore.saveSelectedSessionKey('GROUP:42');
    final sourceStore = ChatBackupStore(sourceDb);
    await sourceStore.mergeAccount(
      accountUserId: 7,
      snapshot: _snapshot(
        content: jsonEncode({
          'serverimg_url': 'https://cdn.example.com/image.png',
          'width': 1280,
          'height': 720,
        }),
        cachedAt: 100,
      ),
    );
    final service = ChatBackupService(
      store: sourceStore,
      sessionStore: sourceSessionStore,
      now: () => DateTime(2026, 7, 10, 12, 30),
    );

    final exported = await service.exportAccount(accountUserId: 7);

    expect(exported.fileName, '响应_7_20260710_123000.respbackup');
    expect(exported.manifest.messageCount, 1);
    expect(exported.manifest.isComplete, isFalse);
    final archive = ZipDecoder().decodeBytes(exported.bytes, verify: true);
    for (final file in archive.where((entry) => entry.isFile)) {
      final text = utf8.decode(file.readBytes()!);
      expect(text, isNot(contains(realJwt)));
      expect(text, isNot(contains('"jwt"')));
    }
    await sourceDb.close();

    SharedPreferences.setMockInitialValues({});
    final targetDb = AppDatabase(NativeDatabase.memory());
    addTearDown(targetDb.close);
    final targetSessions = SessionStore();
    final targetStore = ChatBackupStore(targetDb);
    final imported = await ChatBackupService(
      store: targetStore,
      sessionStore: targetSessions,
    ).importBackup(bytes: exported.bytes, makeCurrent: true);

    expect(imported.account.userId, 7);
    expect(imported.account.jwt, isNot(realJwt));
    final restoredSession = AuthSession.fromJwt(imported.account.jwt);
    expect(restoredSession.userId, 7);
    expect(restoredSession.claims['resp_backup'], isTrue);
    expect(await targetSessions.loadSelectedSessionKey(), 'GROUP:42');
    final restored = await targetStore.readAccount(7);
    expect(restored.messages, hasLength(1));
    expect(restored.messages.single.content, contains('image.png'));
    expect(restored.home?.snapshotJson, contains('Class Group'));
    final bootstrap = await HomeCacheStore(
      targetDb,
    ).getBootstrap(accountUserId: 7);
    expect(bootstrap?.threads.single.title, 'Class Group');
    final visibleMessages = await MessageCacheStore(targetDb).getRecentMessages(
      accountUserId: 7,
      session: const SessionRef(id: 42, type: SessionType.group),
    );
    expect(visibleMessages.single.payload.url, contains('image.png'));
  });

  test('merge keeps existing jwt and newer local messages', () async {
    SharedPreferences.setMockInitialValues({});
    final sourceDb = AppDatabase(NativeDatabase.memory());
    final sourceSessions = SessionStore();
    await sourceSessions.saveJwt(_jwt({'uid': 7}));
    final sourceStore = ChatBackupStore(sourceDb);
    await sourceStore.mergeAccount(
      accountUserId: 7,
      snapshot: _snapshot(content: 'backup-old', cachedAt: 100),
    );
    final exported = await ChatBackupService(
      store: sourceStore,
      sessionStore: sourceSessions,
    ).exportAccount(accountUserId: 7);
    await sourceDb.close();

    SharedPreferences.setMockInitialValues({});
    final targetDb = AppDatabase(NativeDatabase.memory());
    addTearDown(targetDb.close);
    final targetSessions = SessionStore();
    final existingJwt = _jwt({'uid': 7, 'did': 'still-saved'});
    await targetSessions.saveJwt(existingJwt);
    final targetStore = ChatBackupStore(targetDb);
    await targetStore.mergeAccount(
      accountUserId: 7,
      snapshot: ChatBackupDatabaseSnapshot(
        messages: [
          _message(content: 'local-newer', cachedAt: 200),
          _message(
            messageKey: 'msg:2',
            msgId: 2,
            content: 'local-only',
            cachedAt: 200,
          ),
        ],
        sessionStates: const [],
        home: null,
      ),
    );

    final result = await ChatBackupService(
      store: targetStore,
      sessionStore: targetSessions,
    ).importBackup(bytes: exported.bytes);

    expect(result.account.jwt, existingJwt);
    final merged = await targetStore.readAccount(7);
    expect(merged.messages, hasLength(2));
    expect(
      merged.messages.firstWhere((item) => item.messageKey == 'msg:1').content,
      'local-newer',
    );
    expect(merged.messages.any((item) => item.content == 'local-only'), isTrue);
  });

  test('rejects truncated backup before writing data', () async {
    SharedPreferences.setMockInitialValues({});
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final store = ChatBackupStore(db);
    final sessions = SessionStore();

    await expectLater(
      ChatBackupService(
        store: store,
        sessionStore: sessions,
      ).importBackup(bytes: Uint8List.fromList([0x50, 0x4b, 0x03, 0x04])),
      throwsA(isA<ChatBackupException>()),
    );
    expect((await store.readAccount(7)).messages, isEmpty);
  });
}

ChatBackupDatabaseSnapshot _snapshot({
  required String content,
  required int cachedAt,
}) {
  return ChatBackupDatabaseSnapshot(
    messages: [_message(content: content, cachedAt: cachedAt)],
    sessionStates: [
      ChatBackupSessionStateRecord(
        sessionType: 'GROUP',
        sessionId: 42,
        earliestMsgId: 1,
        latestMsgId: 1,
        reachedHistoryStart: false,
        lastSyncAt: cachedAt,
      ),
    ],
    home: ChatBackupHomeRecord(
      snapshotJson: jsonEncode({
        'currentUser': null,
        'contacts': <String, Object?>{},
        'groups': <String, Object?>{},
        'contactDirectory': <Object?>[],
        'threads': [
          {
            'session': {'id': 42, 'type': 'GROUP'},
            'title': 'Class Group',
            'subtitle': 'CLASS',
            'avatarUrl': '',
            'membersCount': 30,
            'lastActivityTime': 1000,
            'pinned': false,
            'muted': false,
            'unreadCount': 0,
          },
        ],
      }),
      cachedAt: cachedAt,
    ),
  );
}

ChatBackupMessageRecord _message({
  String messageKey = 'msg:1',
  int msgId = 1,
  required String content,
  required int cachedAt,
}) {
  final raw = {
    'fromId': 7,
    'sessionId': 42,
    'toId': 42,
    'sessionType': 'GROUP',
    'token': 'token-$msgId',
    'msgId': msgId,
    'type': 'GROUP_IMAGE',
    'content': content,
    'createdTime': 1000 + msgId,
    'status': '',
    'extend': '',
    'sendTime': 1000 + msgId,
    'flag': 0,
    'read': true,
    'quote': '',
  };
  return ChatBackupMessageRecord(
    sessionType: 'GROUP',
    sessionId: 42,
    messageKey: messageKey,
    msgId: msgId,
    token: 'token-$msgId',
    kind: 'GROUP_IMAGE',
    payloadType: 'image',
    fromId: 7,
    fromName: '',
    toId: 42,
    content: content,
    quote: '',
    createdTime: 1000 + msgId,
    status: '',
    extend: '',
    sendTime: 1000 + msgId,
    flag: 0,
    read: true,
    rawJson: jsonEncode(raw),
    cachedAt: cachedAt,
  );
}

String _jwt(Map<String, Object?> payload) {
  final encoded = base64Url
      .encode(utf8.encode(jsonEncode(payload)))
      .replaceAll('=', '');
  return 'header.$encoded.signature';
}
