import 'dart:convert';

import 'package:drift/drift.dart';

import '../models.dart';
import 'app_database.dart';

class MessageCacheStore {
  MessageCacheStore(
    this._db, {
    DateTime Function()? now,
    this.maxMessagesPerSession = 0,
  }) : _now = now ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;
  final int maxMessagesPerSession;

  Future<List<ChatMessage>> getRecentMessages({
    required int accountUserId,
    required SessionRef session,
    int limit = 80,
  }) async {
    final query = _db.select(_db.cachedMessages)
      ..where(
        (row) =>
            row.accountUserId.equals(accountUserId) &
            row.sessionType.equals(session.type.wireName) &
            row.sessionId.equals(session.id),
      )
      ..orderBy([
        (row) =>
            OrderingTerm(expression: row.createdTime, mode: OrderingMode.desc),
        (row) => OrderingTerm(expression: row.msgId, mode: OrderingMode.desc),
      ])
      ..limit(limit);
    final rows = await query.get();
    return rows.reversed.map(_rowToMessage).toList(growable: false);
  }

  Future<List<ChatMessage>> getMessagesBefore({
    required int accountUserId,
    required SessionRef session,
    required int beforeMsgId,
    int limit = 50,
  }) async {
    if (beforeMsgId <= 0) return const [];
    final query = _db.select(_db.cachedMessages)
      ..where(
        (row) =>
            row.accountUserId.equals(accountUserId) &
            row.sessionType.equals(session.type.wireName) &
            row.sessionId.equals(session.id) &
            row.msgId.isBiggerThanValue(0) &
            row.msgId.isSmallerThanValue(beforeMsgId),
      )
      ..orderBy([
        (row) => OrderingTerm(expression: row.msgId, mode: OrderingMode.desc),
      ])
      ..limit(limit);
    final rows = await query.get();
    return rows.reversed.map(_rowToMessage).toList(growable: false);
  }

  Future<ChatMessage?> firstMessageOnDate({
    required int accountUserId,
    required SessionRef session,
    required DateTime date,
    Set<ChatMessagePayloadType>? payloadTypes,
  }) async {
    final range = _dayRange(date);
    final query = _db.select(_db.cachedMessages)
      ..where(
        (row) =>
            row.accountUserId.equals(accountUserId) &
            row.sessionType.equals(session.type.wireName) &
            row.sessionId.equals(session.id) &
            _isVisibleMessage(row) &
            row.createdTime.isBiggerOrEqualValue(range.start) &
            row.createdTime.isSmallerThanValue(range.end),
      )
      ..orderBy([
        (row) =>
            OrderingTerm(expression: row.createdTime, mode: OrderingMode.asc),
        (row) => OrderingTerm(expression: row.msgId, mode: OrderingMode.asc),
      ])
      ..limit(1);
    final types = payloadTypes
        ?.map((type) => type.name)
        .toList(growable: false);
    if (types != null && types.isNotEmpty) {
      query.where((row) => row.payloadType.isIn(types));
    }
    final row = await query.getSingleOrNull();
    return row == null ? null : _rowToMessage(row);
  }

  Future<ChatMessage?> nearestMessageToDate({
    required int accountUserId,
    required SessionRef session,
    required DateTime date,
    Set<ChatMessagePayloadType>? payloadTypes,
  }) async {
    final targetMillis = DateTime(
      date.year,
      date.month,
      date.day,
    ).millisecondsSinceEpoch;
    final before = await _nearestMessageCandidate(
      accountUserId: accountUserId,
      session: session,
      targetMillis: targetMillis,
      payloadTypes: payloadTypes,
      beforeTarget: true,
    );
    final after = await _nearestMessageCandidate(
      accountUserId: accountUserId,
      session: session,
      targetMillis: targetMillis,
      payloadTypes: payloadTypes,
      beforeTarget: false,
    );
    final row = _nearestRow(targetMillis, before: before, after: after);
    return row == null ? null : _rowToMessage(row);
  }

  Future<List<ChatMessage>> searchMessages({
    required int accountUserId,
    required SessionRef session,
    required String queryText,
    Set<ChatMessagePayloadType>? payloadTypes,
    int limit = 200,
  }) async {
    final normalized = queryText.trim();
    if (normalized.isEmpty) return const [];
    final escaped = normalized
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    final query = _db.select(_db.cachedMessages)
      ..where(
        (row) =>
            row.accountUserId.equals(accountUserId) &
            row.sessionType.equals(session.type.wireName) &
            row.sessionId.equals(session.id) &
            _isVisibleMessage(row) &
            (row.content.like('%$escaped%', escapeChar: r'\') |
                row.rawJson.like('%$escaped%', escapeChar: r'\') |
                row.quote.like('%$escaped%', escapeChar: r'\')),
      )
      ..orderBy([
        (row) =>
            OrderingTerm(expression: row.createdTime, mode: OrderingMode.asc),
        (row) => OrderingTerm(expression: row.msgId, mode: OrderingMode.asc),
      ])
      ..limit(limit);
    final types = payloadTypes
        ?.map((type) => type.name)
        .toList(growable: false);
    if (types != null && types.isNotEmpty) {
      query.where((row) => row.payloadType.isIn(types));
    }
    final rows = await query.get();
    return rows.map(_rowToMessage).toList(growable: false);
  }

  Future<void> upsertMessages({
    required int accountUserId,
    required SessionRef session,
    required Iterable<ChatMessage> messages,
    bool reachedHistoryStart = false,
  }) async {
    final items = messages.toList(growable: false);
    final entries = items
        .map(
          (message) => _messageToCompanion(
            accountUserId: accountUserId,
            session: session,
            message: message,
          ),
        )
        .toList(growable: false);
    if (entries.isEmpty) {
      if (reachedHistoryStart) {
        await _updateSessionState(
          accountUserId: accountUserId,
          session: session,
          messages: const [],
          reachedHistoryStart: true,
        );
      }
      return;
    }

    await _db.batch((batch) {
      batch.insertAllOnConflictUpdate(_db.cachedMessages, entries);
    });
    await _updateSessionState(
      accountUserId: accountUserId,
      session: session,
      messages: items,
      reachedHistoryStart: reachedHistoryStart,
    );
    await _pruneSessionIfNeeded(accountUserId: accountUserId, session: session);
  }

  Future<void> deleteSession({
    required int accountUserId,
    required SessionRef session,
  }) async {
    await (_db.delete(_db.cachedMessages)..where(
          (row) =>
              row.accountUserId.equals(accountUserId) &
              row.sessionType.equals(session.type.wireName) &
              row.sessionId.equals(session.id),
        ))
        .go();
    await (_db.delete(_db.sessionCacheStates)..where(
          (row) =>
              row.accountUserId.equals(accountUserId) &
              row.sessionType.equals(session.type.wireName) &
              row.sessionId.equals(session.id),
        ))
        .go();
  }

  Future<void> deleteAccount(int accountUserId) async {
    await (_db.delete(
      _db.cachedMessages,
    )..where((row) => row.accountUserId.equals(accountUserId))).go();
    await (_db.delete(
      _db.sessionCacheStates,
    )..where((row) => row.accountUserId.equals(accountUserId))).go();
  }

  Future<MessageCacheStats> statsForAccount({
    required int accountUserId,
    SessionRef? currentSession,
  }) async {
    final totalMessages = await _countMessages(accountUserId: accountUserId);
    final currentSessionMessages = currentSession == null
        ? 0
        : await _countMessages(
            accountUserId: accountUserId,
            session: currentSession,
          );
    final cachedSessions = await _countSessions(accountUserId);
    final fullyCachedSessions = await _countFullyCachedSessions(accountUserId);
    final currentSessionFullyCached = currentSession == null
        ? false
        : await _isSessionFullyCached(
            accountUserId: accountUserId,
            session: currentSession,
          );
    return MessageCacheStats(
      totalMessages: totalMessages,
      currentSessionMessages: currentSessionMessages,
      cachedSessions: cachedSessions,
      fullyCachedSessions: fullyCachedSessions,
      currentSessionFullyCached: currentSessionFullyCached,
    );
  }

  Future<bool> isSessionFullyCached({
    required int accountUserId,
    required SessionRef session,
  }) {
    return _isSessionFullyCached(
      accountUserId: accountUserId,
      session: session,
    );
  }

  Future<void> close() => _db.close();

  Future<int> _countMessages({
    required int accountUserId,
    SessionRef? session,
  }) async {
    final count = _db.cachedMessages.messageKey.count();
    final query = _db.selectOnly(_db.cachedMessages)
      ..addColumns([count])
      ..where(_db.cachedMessages.accountUserId.equals(accountUserId));
    if (session != null) {
      query.where(
        _db.cachedMessages.sessionType.equals(session.type.wireName) &
            _db.cachedMessages.sessionId.equals(session.id),
      );
    }
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  Future<int> _countSessions(int accountUserId) async {
    final count = _db.sessionCacheStates.sessionId.count();
    final query = _db.selectOnly(_db.sessionCacheStates)
      ..addColumns([count])
      ..where(_db.sessionCacheStates.accountUserId.equals(accountUserId));
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  Future<int> _countFullyCachedSessions(int accountUserId) async {
    final count = _db.sessionCacheStates.sessionId.count();
    final query = _db.selectOnly(_db.sessionCacheStates)
      ..addColumns([count])
      ..where(
        _db.sessionCacheStates.accountUserId.equals(accountUserId) &
            _db.sessionCacheStates.reachedHistoryStart.equals(true),
      );
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  Future<bool> _isSessionFullyCached({
    required int accountUserId,
    required SessionRef session,
  }) async {
    final state =
        await (_db.select(_db.sessionCacheStates)..where(
              (row) =>
                  row.accountUserId.equals(accountUserId) &
                  row.sessionType.equals(session.type.wireName) &
                  row.sessionId.equals(session.id),
            ))
            .getSingleOrNull();
    return state?.reachedHistoryStart ?? false;
  }

  Future<CachedMessage?> _nearestMessageCandidate({
    required int accountUserId,
    required SessionRef session,
    required int targetMillis,
    required bool beforeTarget,
    Set<ChatMessagePayloadType>? payloadTypes,
  }) async {
    final query = _db.select(_db.cachedMessages)
      ..where(
        (row) =>
            row.accountUserId.equals(accountUserId) &
            row.sessionType.equals(session.type.wireName) &
            row.sessionId.equals(session.id) &
            _isVisibleMessage(row) &
            (beforeTarget
                ? row.createdTime.isSmallerThanValue(targetMillis)
                : row.createdTime.isBiggerOrEqualValue(targetMillis)),
      )
      ..orderBy([
        (row) => OrderingTerm(
          expression: row.createdTime,
          mode: beforeTarget ? OrderingMode.desc : OrderingMode.asc,
        ),
        (row) => OrderingTerm(
          expression: row.msgId,
          mode: beforeTarget ? OrderingMode.desc : OrderingMode.asc,
        ),
      ])
      ..limit(1);
    final types = payloadTypes
        ?.map((type) => type.name)
        .toList(growable: false);
    if (types != null && types.isNotEmpty) {
      query.where((row) => row.payloadType.isIn(types));
    }
    return query.getSingleOrNull();
  }

  Expression<bool> _isVisibleMessage($CachedMessagesTable row) {
    return (row.status.like('REVOKE%') | row.status.equals('DELETED')).not();
  }

  CachedMessage? _nearestRow(
    int targetMillis, {
    required CachedMessage? before,
    required CachedMessage? after,
  }) {
    if (before == null) return after;
    if (after == null) return before;
    final beforeDistance = (targetMillis - before.createdTime).abs();
    final afterDistance = (after.createdTime - targetMillis).abs();
    if (afterDistance < beforeDistance) return after;
    return before;
  }

  Future<void> _updateSessionState({
    required int accountUserId,
    required SessionRef session,
    required Iterable<ChatMessage> messages,
    required bool reachedHistoryStart,
  }) async {
    final validMsgIds = messages
        .map((message) => message.msgId)
        .where((msgId) => msgId > 0)
        .toList(growable: false);
    if (validMsgIds.isEmpty && !reachedHistoryStart) return;

    validMsgIds.sort();
    final state =
        await (_db.select(_db.sessionCacheStates)..where(
              (row) =>
                  row.accountUserId.equals(accountUserId) &
                  row.sessionType.equals(session.type.wireName) &
                  row.sessionId.equals(session.id),
            ))
            .getSingleOrNull();

    final earliest = validMsgIds.isEmpty
        ? state?.earliestMsgId ?? 0
        : _nonZeroMin(state?.earliestMsgId ?? 0, validMsgIds.first);
    final latest = validMsgIds.isEmpty
        ? state?.latestMsgId ?? 0
        : _nonZeroMax(state?.latestMsgId ?? 0, validMsgIds.last);

    await _db
        .into(_db.sessionCacheStates)
        .insertOnConflictUpdate(
          SessionCacheStatesCompanion.insert(
            accountUserId: accountUserId,
            sessionType: session.type.wireName,
            sessionId: session.id,
            earliestMsgId: Value(earliest),
            latestMsgId: Value(latest),
            reachedHistoryStart: Value(
              reachedHistoryStart || (state?.reachedHistoryStart ?? false),
            ),
            lastSyncAt: Value(_now().millisecondsSinceEpoch),
          ),
        );
  }

  Future<void> _pruneSessionIfNeeded({
    required int accountUserId,
    required SessionRef session,
  }) async {
    if (maxMessagesPerSession <= 0) return;
    final count = await _countMessages(
      accountUserId: accountUserId,
      session: session,
    );
    final overflow = count - maxMessagesPerSession;
    if (overflow <= 0) return;

    final oldRows =
        await (_db.select(_db.cachedMessages)
              ..where(
                (row) =>
                    row.accountUserId.equals(accountUserId) &
                    row.sessionType.equals(session.type.wireName) &
                    row.sessionId.equals(session.id),
              )
              ..orderBy([
                (row) => OrderingTerm(
                  expression: row.createdTime,
                  mode: OrderingMode.asc,
                ),
                (row) =>
                    OrderingTerm(expression: row.msgId, mode: OrderingMode.asc),
              ])
              ..limit(overflow))
            .get();
    if (oldRows.isEmpty) return;

    await _db.batch((batch) {
      for (final row in oldRows) {
        batch.delete(
          _db.cachedMessages,
          CachedMessagesCompanion(
            accountUserId: Value(row.accountUserId),
            sessionType: Value(row.sessionType),
            sessionId: Value(row.sessionId),
            messageKey: Value(row.messageKey),
          ),
        );
      }
    });
    await _refreshSessionState(accountUserId: accountUserId, session: session);
  }

  Future<void> _refreshSessionState({
    required int accountUserId,
    required SessionRef session,
  }) async {
    final rows =
        await (_db.select(_db.cachedMessages)
              ..where(
                (row) =>
                    row.accountUserId.equals(accountUserId) &
                    row.sessionType.equals(session.type.wireName) &
                    row.sessionId.equals(session.id) &
                    row.msgId.isBiggerThanValue(0),
              )
              ..orderBy([
                (row) =>
                    OrderingTerm(expression: row.msgId, mode: OrderingMode.asc),
              ]))
            .get();
    final state =
        await (_db.select(_db.sessionCacheStates)..where(
              (row) =>
                  row.accountUserId.equals(accountUserId) &
                  row.sessionType.equals(session.type.wireName) &
                  row.sessionId.equals(session.id),
            ))
            .getSingleOrNull();
    if (state == null) return;

    final earliest = rows.isEmpty ? 0 : rows.first.msgId;
    final latest = rows.isEmpty ? 0 : rows.last.msgId;
    await _db
        .into(_db.sessionCacheStates)
        .insertOnConflictUpdate(
          SessionCacheStatesCompanion.insert(
            accountUserId: accountUserId,
            sessionType: session.type.wireName,
            sessionId: session.id,
            earliestMsgId: Value(earliest),
            latestMsgId: Value(latest),
            reachedHistoryStart: Value(
              state.reachedHistoryStart && earliest == state.earliestMsgId,
            ),
            lastSyncAt: Value(state.lastSyncAt),
          ),
        );
  }

  CachedMessagesCompanion _messageToCompanion({
    required int accountUserId,
    required SessionRef session,
    required ChatMessage message,
  }) {
    final rawJson = jsonEncode(message.toJson());
    return CachedMessagesCompanion.insert(
      accountUserId: accountUserId,
      sessionType: session.type.wireName,
      sessionId: session.id,
      messageKey: _messageKey(message),
      msgId: message.msgId,
      token: message.token,
      kind: message.typeName,
      payloadType: message.payload.type.name,
      fromId: message.fromId,
      fromName: '',
      toId: message.toId,
      content: message.content,
      quote: message.quote,
      createdTime: message.createdTime,
      status: message.status,
      extend: message.extend,
      sendTime: message.sendTime,
      flag: message.flag,
      read: message.read,
      rawJson: rawJson,
      cachedAt: _now().millisecondsSinceEpoch,
    );
  }

  ChatMessage _rowToMessage(CachedMessage row) {
    final raw = row.rawJson.trim();
    if (raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          return ChatMessage.fromJson(
            decoded.map((key, value) => MapEntry(key.toString(), value)),
            sessionFallback: SessionRef(
              id: row.sessionId,
              type: SessionType.fromWire(row.sessionType),
            ),
          );
        }
      } catch (_) {
        // Fall back to column data below when older cache rows contain bad JSON.
      }
    }

    return ChatMessage(
      fromId: row.fromId,
      sessionId: row.sessionId,
      toId: row.toId,
      sessionType: SessionType.fromWire(row.sessionType),
      token: row.token,
      msgId: row.msgId,
      kind: MessageKind.fromWire(row.kind),
      typeName: row.kind,
      content: row.content,
      createdTime: row.createdTime,
      status: row.status,
      extend: row.extend,
      sendTime: row.sendTime,
      flag: row.flag,
      read: row.read,
      quote: row.quote,
    );
  }

  String _messageKey(ChatMessage message) {
    if (message.msgId > 0) return 'msg:${message.msgId}';
    if (message.token.isNotEmpty) return 'token:${message.token}';
    return 'local:${message.sessionId}:${message.createdTime}:${message.fromId}';
  }

  int _nonZeroMin(int a, int b) {
    if (a <= 0) return b;
    if (b <= 0) return a;
    return a < b ? a : b;
  }

  int _nonZeroMax(int a, int b) {
    if (a <= 0) return b;
    if (b <= 0) return a;
    return a > b ? a : b;
  }

  ({int start, int end}) _dayRange(DateTime date) {
    final start = DateTime(date.year, date.month, date.day);
    final end = start.add(const Duration(days: 1));
    return (
      start: start.millisecondsSinceEpoch,
      end: end.millisecondsSinceEpoch,
    );
  }
}

class MessageCacheStats {
  const MessageCacheStats({
    required this.totalMessages,
    required this.currentSessionMessages,
    required this.cachedSessions,
    this.hasHomeSnapshot = false,
    this.fullyCachedSessions = 0,
    this.currentSessionFullyCached = false,
  });

  final int totalMessages;
  final int currentSessionMessages;
  final int cachedSessions;
  final bool hasHomeSnapshot;
  final int fullyCachedSessions;
  final bool currentSessionFullyCached;
}
