import 'package:drift/drift.dart';

import 'app_database.dart';

class ChatBackupStore {
  ChatBackupStore(this._db);

  final AppDatabase _db;

  Future<ChatBackupDatabaseSnapshot> readAccount(int accountUserId) {
    return _db.transaction(() async {
      final messages =
          await (_db.select(_db.cachedMessages)
                ..where((row) => row.accountUserId.equals(accountUserId))
                ..orderBy([
                  (row) => OrderingTerm(expression: row.sessionType),
                  (row) => OrderingTerm(expression: row.sessionId),
                  (row) => OrderingTerm(expression: row.createdTime),
                  (row) => OrderingTerm(expression: row.msgId),
                ]))
              .get();
      final states =
          await (_db.select(_db.sessionCacheStates)
                ..where((row) => row.accountUserId.equals(accountUserId))
                ..orderBy([
                  (row) => OrderingTerm(expression: row.sessionType),
                  (row) => OrderingTerm(expression: row.sessionId),
                ]))
              .get();
      final home =
          await (_db.select(_db.homeBootstrapCaches)
                ..where((row) => row.accountUserId.equals(accountUserId)))
              .getSingleOrNull();
      return ChatBackupDatabaseSnapshot(
        messages: messages
            .map(ChatBackupMessageRecord.fromRow)
            .toList(growable: false),
        sessionStates: states
            .map(ChatBackupSessionStateRecord.fromRow)
            .toList(growable: false),
        home: home == null ? null : ChatBackupHomeRecord.fromRow(home),
      );
    });
  }

  Future<ChatBackupMergeResult> mergeAccount({
    required int accountUserId,
    required ChatBackupDatabaseSnapshot snapshot,
  }) {
    return _db.transaction(() async {
      final existingMessages = await (_db.select(
        _db.cachedMessages,
      )..where((row) => row.accountUserId.equals(accountUserId))).get();
      final existingCachedAt = {
        for (final row in existingMessages)
          _messageIdentity(row.sessionType, row.sessionId, row.messageKey):
              row.cachedAt,
      };
      final importedByIdentity = <String, ChatBackupMessageRecord>{};
      for (final record in snapshot.messages) {
        final identity = _messageIdentity(
          record.sessionType,
          record.sessionId,
          record.messageKey,
        );
        final previous = importedByIdentity[identity];
        if (previous == null || record.cachedAt >= previous.cachedAt) {
          importedByIdentity[identity] = record;
        }
      }
      final messagesToWrite = importedByIdentity.entries
          .where(
            (entry) =>
                entry.value.cachedAt >= (existingCachedAt[entry.key] ?? -1),
          )
          .map((entry) => entry.value.toCompanion(accountUserId: accountUserId))
          .toList(growable: false);
      if (messagesToWrite.isNotEmpty) {
        await _db.batch((batch) {
          batch.insertAllOnConflictUpdate(_db.cachedMessages, messagesToWrite);
        });
      }

      final existingStates = await (_db.select(
        _db.sessionCacheStates,
      )..where((row) => row.accountUserId.equals(accountUserId))).get();
      final statesByIdentity = <String, ChatBackupSessionStateRecord>{
        for (final row in existingStates)
          _sessionIdentity(row.sessionType, row.sessionId):
              ChatBackupSessionStateRecord.fromRow(row),
      };
      for (final incoming in snapshot.sessionStates) {
        final identity = _sessionIdentity(
          incoming.sessionType,
          incoming.sessionId,
        );
        final existing = statesByIdentity[identity];
        statesByIdentity[identity] = existing == null
            ? incoming
            : existing.merge(incoming);
      }
      if (statesByIdentity.isNotEmpty) {
        await _db.batch((batch) {
          batch.insertAllOnConflictUpdate(
            _db.sessionCacheStates,
            statesByIdentity.values
                .map((state) => state.toCompanion(accountUserId: accountUserId))
                .toList(growable: false),
          );
        });
      }

      final incomingHome = snapshot.home;
      var homeUpdated = false;
      if (incomingHome != null) {
        final existingHome =
            await (_db.select(_db.homeBootstrapCaches)
                  ..where((row) => row.accountUserId.equals(accountUserId)))
                .getSingleOrNull();
        if (existingHome == null ||
            incomingHome.cachedAt >= existingHome.cachedAt) {
          await _db
              .into(_db.homeBootstrapCaches)
              .insertOnConflictUpdate(
                incomingHome.toCompanion(accountUserId: accountUserId),
              );
          homeUpdated = true;
        }
      }

      return ChatBackupMergeResult(
        importedMessages: messagesToWrite.length,
        totalBackupMessages: snapshot.messages.length,
        importedSessionStates: snapshot.sessionStates.length,
        homeUpdated: homeUpdated,
      );
    });
  }

  static String _messageIdentity(
    String sessionType,
    int sessionId,
    String messageKey,
  ) => '$sessionType:$sessionId:$messageKey';

  static String _sessionIdentity(String sessionType, int sessionId) =>
      '$sessionType:$sessionId';
}

class ChatBackupDatabaseSnapshot {
  const ChatBackupDatabaseSnapshot({
    required this.messages,
    required this.sessionStates,
    required this.home,
  });

  final List<ChatBackupMessageRecord> messages;
  final List<ChatBackupSessionStateRecord> sessionStates;
  final ChatBackupHomeRecord? home;
}

class ChatBackupMergeResult {
  const ChatBackupMergeResult({
    required this.importedMessages,
    required this.totalBackupMessages,
    required this.importedSessionStates,
    required this.homeUpdated,
  });

  final int importedMessages;
  final int totalBackupMessages;
  final int importedSessionStates;
  final bool homeUpdated;
}

class ChatBackupMessageRecord {
  const ChatBackupMessageRecord({
    required this.sessionType,
    required this.sessionId,
    required this.messageKey,
    required this.msgId,
    required this.token,
    required this.kind,
    required this.payloadType,
    required this.fromId,
    required this.fromName,
    required this.toId,
    required this.content,
    required this.quote,
    required this.createdTime,
    required this.status,
    required this.extend,
    required this.sendTime,
    required this.flag,
    required this.read,
    required this.rawJson,
    required this.cachedAt,
  });

  factory ChatBackupMessageRecord.fromRow(CachedMessage row) {
    return ChatBackupMessageRecord(
      sessionType: row.sessionType,
      sessionId: row.sessionId,
      messageKey: row.messageKey,
      msgId: row.msgId,
      token: row.token,
      kind: row.kind,
      payloadType: row.payloadType,
      fromId: row.fromId,
      fromName: row.fromName,
      toId: row.toId,
      content: row.content,
      quote: row.quote,
      createdTime: row.createdTime,
      status: row.status,
      extend: row.extend,
      sendTime: row.sendTime,
      flag: row.flag,
      read: row.read,
      rawJson: row.rawJson,
      cachedAt: row.cachedAt,
    );
  }

  factory ChatBackupMessageRecord.fromJson(Map<String, Object?> json) {
    return ChatBackupMessageRecord(
      sessionType: _string(json['sessionType']),
      sessionId: _integer(json['sessionId']),
      messageKey: _string(json['messageKey']),
      msgId: _integer(json['msgId']),
      token: _string(json['token']),
      kind: _string(json['kind']),
      payloadType: _string(json['payloadType']),
      fromId: _integer(json['fromId']),
      fromName: _string(json['fromName']),
      toId: _integer(json['toId']),
      content: _string(json['content']),
      quote: _string(json['quote']),
      createdTime: _integer(json['createdTime']),
      status: _string(json['status']),
      extend: _string(json['extend']),
      sendTime: _integer(json['sendTime']),
      flag: _integer(json['flag']),
      read: _boolean(json['read']),
      rawJson: _string(json['rawJson']),
      cachedAt: _integer(json['cachedAt']),
    );
  }

  final String sessionType;
  final int sessionId;
  final String messageKey;
  final int msgId;
  final String token;
  final String kind;
  final String payloadType;
  final int fromId;
  final String fromName;
  final int toId;
  final String content;
  final String quote;
  final int createdTime;
  final String status;
  final String extend;
  final int sendTime;
  final int flag;
  final bool read;
  final String rawJson;
  final int cachedAt;

  Map<String, Object?> toJson() => {
    'sessionType': sessionType,
    'sessionId': sessionId,
    'messageKey': messageKey,
    'msgId': msgId,
    'token': token,
    'kind': kind,
    'payloadType': payloadType,
    'fromId': fromId,
    'fromName': fromName,
    'toId': toId,
    'content': content,
    'quote': quote,
    'createdTime': createdTime,
    'status': status,
    'extend': extend,
    'sendTime': sendTime,
    'flag': flag,
    'read': read,
    'rawJson': rawJson,
    'cachedAt': cachedAt,
  };

  CachedMessagesCompanion toCompanion({required int accountUserId}) {
    return CachedMessagesCompanion.insert(
      accountUserId: accountUserId,
      sessionType: sessionType,
      sessionId: sessionId,
      messageKey: messageKey,
      msgId: msgId,
      token: token,
      kind: kind,
      payloadType: payloadType,
      fromId: fromId,
      fromName: fromName,
      toId: toId,
      content: content,
      quote: quote,
      createdTime: createdTime,
      status: status,
      extend: extend,
      sendTime: sendTime,
      flag: flag,
      read: read,
      rawJson: rawJson,
      cachedAt: cachedAt,
    );
  }
}

class ChatBackupSessionStateRecord {
  const ChatBackupSessionStateRecord({
    required this.sessionType,
    required this.sessionId,
    required this.earliestMsgId,
    required this.latestMsgId,
    required this.reachedHistoryStart,
    required this.lastSyncAt,
  });

  factory ChatBackupSessionStateRecord.fromRow(SessionCacheState row) {
    return ChatBackupSessionStateRecord(
      sessionType: row.sessionType,
      sessionId: row.sessionId,
      earliestMsgId: row.earliestMsgId,
      latestMsgId: row.latestMsgId,
      reachedHistoryStart: row.reachedHistoryStart,
      lastSyncAt: row.lastSyncAt,
    );
  }

  factory ChatBackupSessionStateRecord.fromJson(Map<String, Object?> json) {
    return ChatBackupSessionStateRecord(
      sessionType: _string(json['sessionType']),
      sessionId: _integer(json['sessionId']),
      earliestMsgId: _integer(json['earliestMsgId']),
      latestMsgId: _integer(json['latestMsgId']),
      reachedHistoryStart: _boolean(json['reachedHistoryStart']),
      lastSyncAt: _integer(json['lastSyncAt']),
    );
  }

  final String sessionType;
  final int sessionId;
  final int earliestMsgId;
  final int latestMsgId;
  final bool reachedHistoryStart;
  final int lastSyncAt;

  Map<String, Object?> toJson() => {
    'sessionType': sessionType,
    'sessionId': sessionId,
    'earliestMsgId': earliestMsgId,
    'latestMsgId': latestMsgId,
    'reachedHistoryStart': reachedHistoryStart,
    'lastSyncAt': lastSyncAt,
  };

  ChatBackupSessionStateRecord merge(ChatBackupSessionStateRecord other) {
    return ChatBackupSessionStateRecord(
      sessionType: sessionType,
      sessionId: sessionId,
      earliestMsgId: _nonZeroMin(earliestMsgId, other.earliestMsgId),
      latestMsgId: _nonZeroMax(latestMsgId, other.latestMsgId),
      reachedHistoryStart: reachedHistoryStart || other.reachedHistoryStart,
      lastSyncAt: _nonZeroMax(lastSyncAt, other.lastSyncAt),
    );
  }

  SessionCacheStatesCompanion toCompanion({required int accountUserId}) {
    return SessionCacheStatesCompanion.insert(
      accountUserId: accountUserId,
      sessionType: sessionType,
      sessionId: sessionId,
      earliestMsgId: Value(earliestMsgId),
      latestMsgId: Value(latestMsgId),
      reachedHistoryStart: Value(reachedHistoryStart),
      lastSyncAt: Value(lastSyncAt),
    );
  }
}

class ChatBackupHomeRecord {
  const ChatBackupHomeRecord({
    required this.snapshotJson,
    required this.cachedAt,
  });

  factory ChatBackupHomeRecord.fromRow(HomeBootstrapCache row) {
    return ChatBackupHomeRecord(
      snapshotJson: row.snapshotJson,
      cachedAt: row.cachedAt,
    );
  }

  factory ChatBackupHomeRecord.fromJson(Map<String, Object?> json) {
    return ChatBackupHomeRecord(
      snapshotJson: _string(json['snapshotJson']),
      cachedAt: _integer(json['cachedAt']),
    );
  }

  final String snapshotJson;
  final int cachedAt;

  Map<String, Object?> toJson() => {
    'snapshotJson': snapshotJson,
    'cachedAt': cachedAt,
  };

  HomeBootstrapCachesCompanion toCompanion({required int accountUserId}) {
    return HomeBootstrapCachesCompanion.insert(
      accountUserId: Value(accountUserId),
      snapshotJson: snapshotJson,
      cachedAt: cachedAt,
    );
  }
}

String _string(Object? value) => value?.toString() ?? '';

int _integer(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

bool _boolean(Object? value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  return value?.toString().toLowerCase() == 'true';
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
