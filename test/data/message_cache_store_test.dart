import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/data/local/app_database.dart';
import 'package:my_resp/data/local/message_cache_store.dart';
import 'package:my_resp/data/models.dart';

void main() {
  late AppDatabase db;
  late MessageCacheStore store;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = MessageCacheStore(
      db,
      now: () => DateTime.fromMillisecondsSinceEpoch(2000),
    );
  });

  tearDown(() async {
    await store.close();
  });

  test('upserts and restores recent messages in chronological order', () async {
    const session = SessionRef(id: 42, type: SessionType.group);
    await store.upsertMessages(
      accountUserId: 7,
      session: session,
      messages: [
        _message(msgId: 2, createdTime: 200),
        _message(msgId: 1, createdTime: 100),
        _message(msgId: 3, createdTime: 300, content: 'old'),
      ],
    );
    await store.upsertMessages(
      accountUserId: 7,
      session: session,
      messages: [_message(msgId: 3, createdTime: 300, content: 'new')],
    );

    final cached = await store.getRecentMessages(
      accountUserId: 7,
      session: session,
      limit: 10,
    );

    expect(cached.map((message) => message.msgId), [1, 2, 3]);
    expect(cached.last.content, 'new');
    expect(cached.last.payload.text, 'new');
  });

  test('loads older cached messages before a message id', () async {
    const session = SessionRef(id: 42, type: SessionType.group);
    await store.upsertMessages(
      accountUserId: 7,
      session: session,
      messages: [
        _message(msgId: 1, createdTime: 100),
        _message(msgId: 2, createdTime: 200),
        _message(msgId: 3, createdTime: 300),
      ],
    );

    final older = await store.getMessagesBefore(
      accountUserId: 7,
      session: session,
      beforeMsgId: 3,
      limit: 1,
    );

    expect(older.map((message) => message.msgId), [2]);
  });

  test('keeps accounts and sessions isolated', () async {
    const group = SessionRef(id: 42, type: SessionType.group);
    const single = SessionRef(id: 42, type: SessionType.single);
    await store.upsertMessages(
      accountUserId: 7,
      session: group,
      messages: [_message(msgId: 1, createdTime: 100, content: 'group')],
    );
    await store.upsertMessages(
      accountUserId: 8,
      session: group,
      messages: [_message(msgId: 2, createdTime: 200, content: 'other')],
    );
    await store.upsertMessages(
      accountUserId: 7,
      session: single,
      messages: [
        _message(
          msgId: 3,
          createdTime: 300,
          content: 'single',
          session: single,
        ),
      ],
    );

    final cached = await store.getRecentMessages(
      accountUserId: 7,
      session: group,
    );

    expect(cached.map((message) => message.content), ['group']);
  });

  test('deletes cached messages for an account', () async {
    const session = SessionRef(id: 42, type: SessionType.group);
    await store.upsertMessages(
      accountUserId: 7,
      session: session,
      messages: [_message(msgId: 1, createdTime: 100)],
    );

    await store.deleteAccount(7);

    final cached = await store.getRecentMessages(
      accountUserId: 7,
      session: session,
    );
    expect(cached, isEmpty);
  });

  test('deletes one cached session without touching other sessions', () async {
    const group = SessionRef(id: 42, type: SessionType.group);
    const single = SessionRef(id: 3, type: SessionType.single);
    await store.upsertMessages(
      accountUserId: 7,
      session: group,
      messages: [_message(msgId: 1, createdTime: 100)],
    );
    await store.upsertMessages(
      accountUserId: 7,
      session: single,
      messages: [_message(msgId: 2, createdTime: 200, session: single)],
    );

    await store.deleteSession(accountUserId: 7, session: group);

    final groupCached = await store.getRecentMessages(
      accountUserId: 7,
      session: group,
    );
    final singleCached = await store.getRecentMessages(
      accountUserId: 7,
      session: single,
    );
    expect(groupCached, isEmpty);
    expect(singleCached.map((message) => message.msgId), [2]);
  });

  test('reports account and current session cache stats', () async {
    const group = SessionRef(id: 42, type: SessionType.group);
    const single = SessionRef(id: 3, type: SessionType.single);
    await store.upsertMessages(
      accountUserId: 7,
      session: group,
      messages: [
        _message(msgId: 1, createdTime: 100),
        _message(msgId: 2, createdTime: 200),
      ],
    );
    await store.upsertMessages(
      accountUserId: 7,
      session: single,
      messages: [_message(msgId: 3, createdTime: 300, session: single)],
    );
    await store.upsertMessages(
      accountUserId: 8,
      session: group,
      messages: [_message(msgId: 4, createdTime: 400)],
    );

    final stats = await store.statsForAccount(
      accountUserId: 7,
      currentSession: group,
    );

    expect(stats.totalMessages, 3);
    expect(stats.currentSessionMessages, 2);
    expect(stats.cachedSessions, 2);
  });

  test('prunes oldest messages when session cache exceeds limit', () async {
    final limitedStore = MessageCacheStore(
      db,
      now: () => DateTime.fromMillisecondsSinceEpoch(2000),
      maxMessagesPerSession: 3,
    );
    const session = SessionRef(id: 42, type: SessionType.group);

    await limitedStore.upsertMessages(
      accountUserId: 7,
      session: session,
      messages: [
        _message(msgId: 1, createdTime: 100),
        _message(msgId: 2, createdTime: 200),
        _message(msgId: 3, createdTime: 300),
        _message(msgId: 4, createdTime: 400),
      ],
    );

    final cached = await limitedStore.getRecentMessages(
      accountUserId: 7,
      session: session,
      limit: 10,
    );
    final stats = await limitedStore.statsForAccount(
      accountUserId: 7,
      currentSession: session,
    );

    expect(cached.map((message) => message.msgId), [2, 3, 4]);
    expect(stats.currentSessionMessages, 3);
    expect(stats.totalMessages, 3);
  });

  test('finds first message on date with payload type filter', () async {
    const session = SessionRef(id: 42, type: SessionType.group);
    final day = DateTime(2026, 6, 8);
    await store.upsertMessages(
      accountUserId: 7,
      session: session,
      messages: [
        _message(
          msgId: 1,
          createdTime: day.add(const Duration(hours: 8)).millisecondsSinceEpoch,
          content: 'text',
        ),
        _message(
          msgId: 2,
          createdTime: day.add(const Duration(hours: 9)).millisecondsSinceEpoch,
          content: '{"serverimg_url":"https://example.test/a.png"}',
          kind: MessageKind.groupImage,
        ),
      ],
    );

    final found = await store.firstMessageOnDate(
      accountUserId: 7,
      session: session,
      date: day,
      payloadTypes: {ChatMessagePayloadType.image},
    );

    expect(found?.msgId, 2);
    expect(found?.payload.type, ChatMessagePayloadType.image);
  });

  test(
    'finds nearest cached message to a date with payload type filter',
    () async {
      const session = SessionRef(id: 42, type: SessionType.group);
      final day = DateTime(2026, 6, 8);
      await store.upsertMessages(
        accountUserId: 7,
        session: session,
        messages: [
          _message(
            msgId: 1,
            createdTime: day
                .subtract(const Duration(days: 5))
                .millisecondsSinceEpoch,
            content: '{"serverimg_url":"https://example.test/old.png"}',
            kind: MessageKind.groupImage,
          ),
          _message(
            msgId: 2,
            createdTime: day
                .subtract(const Duration(days: 1))
                .millisecondsSinceEpoch,
            content: 'near text',
          ),
          _message(
            msgId: 3,
            createdTime: day
                .add(const Duration(days: 2))
                .millisecondsSinceEpoch,
            content: '{"serverimg_url":"https://example.test/new.png"}',
            kind: MessageKind.groupImage,
          ),
        ],
      );

      final found = await store.nearestMessageToDate(
        accountUserId: 7,
        session: session,
        date: day,
        payloadTypes: {ChatMessagePayloadType.image},
      );

      expect(found?.msgId, 3);
      expect(found?.payload.type, ChatMessagePayloadType.image);
    },
  );

  test('searches cached text and raw json content', () async {
    const session = SessionRef(id: 42, type: SessionType.group);
    await store.upsertMessages(
      accountUserId: 7,
      session: session,
      messages: [
        _message(msgId: 1, createdTime: 100, content: 'hello alpha'),
        _message(
          msgId: 2,
          createdTime: 200,
          content: '{"serverimg_url":"https://example.test/beta.png"}',
          kind: MessageKind.groupImage,
        ),
      ],
    );

    final all = await store.searchMessages(
      accountUserId: 7,
      session: session,
      queryText: 'beta',
    );
    final images = await store.searchMessages(
      accountUserId: 7,
      session: session,
      queryText: 'beta',
      payloadTypes: {ChatMessagePayloadType.image},
    );

    expect(all.map((message) => message.msgId), [2]);
    expect(images.map((message) => message.msgId), [2]);
  });
}

ChatMessage _message({
  required int msgId,
  required int createdTime,
  String content = 'hello',
  MessageKind? kind,
  SessionRef session = const SessionRef(id: 42, type: SessionType.group),
}) {
  final resolvedKind =
      kind ??
      (session.type == SessionType.group
          ? MessageKind.groupText
          : MessageKind.singleText);
  return ChatMessage(
    fromId: 7,
    sessionId: session.id,
    toId: session.id,
    sessionType: session.type,
    token: 'token-$msgId',
    msgId: msgId,
    kind: resolvedKind,
    typeName: resolvedKind.wireName,
    content: content,
    createdTime: createdTime,
    status: 'OK',
    extend: '',
    sendTime: createdTime,
    flag: 0,
    read: true,
  );
}
