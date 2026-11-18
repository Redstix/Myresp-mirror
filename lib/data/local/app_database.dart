import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

@TableIndex(
  name: 'cached_messages_session_created_time',
  columns: {
    #accountUserId,
    #sessionType,
    #sessionId,
    IndexedColumn(#createdTime, orderBy: OrderingMode.asc),
  },
)
@TableIndex(
  name: 'cached_messages_session_msg_id',
  columns: {
    #accountUserId,
    #sessionType,
    #sessionId,
    IndexedColumn(#msgId, orderBy: OrderingMode.asc),
  },
)
@TableIndex(
  name: 'cached_messages_session_payload_created_time',
  columns: {
    #accountUserId,
    #sessionType,
    #sessionId,
    #payloadType,
    IndexedColumn(#createdTime, orderBy: OrderingMode.asc),
  },
)
class CachedMessages extends Table {
  IntColumn get accountUserId => integer()();
  TextColumn get sessionType => text()();
  IntColumn get sessionId => integer()();
  TextColumn get messageKey => text()();
  IntColumn get msgId => integer()();
  TextColumn get token => text()();
  TextColumn get kind => text()();
  TextColumn get payloadType => text()();
  IntColumn get fromId => integer()();
  TextColumn get fromName => text()();
  IntColumn get toId => integer()();
  TextColumn get content => text()();
  TextColumn get quote => text()();
  IntColumn get createdTime => integer()();
  TextColumn get status => text()();
  TextColumn get extend => text()();
  IntColumn get sendTime => integer()();
  IntColumn get flag => integer()();
  BoolColumn get read => boolean()();
  TextColumn get rawJson => text()();
  IntColumn get cachedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {
    accountUserId,
    sessionType,
    sessionId,
    messageKey,
  };
}

@TableIndex(name: 'session_cache_states_account', columns: {#accountUserId})
class SessionCacheStates extends Table {
  IntColumn get accountUserId => integer()();
  TextColumn get sessionType => text()();
  IntColumn get sessionId => integer()();
  IntColumn get earliestMsgId => integer().withDefault(const Constant(0))();
  IntColumn get latestMsgId => integer().withDefault(const Constant(0))();
  BoolColumn get reachedHistoryStart =>
      boolean().withDefault(const Constant(false))();
  IntColumn get lastSyncAt => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {accountUserId, sessionType, sessionId};
}

class HomeBootstrapCaches extends Table {
  IntColumn get accountUserId => integer()();
  TextColumn get snapshotJson => text()();
  IntColumn get cachedAt => integer()();

  @override
  Set<Column<Object>> get primaryKey => {accountUserId};
}

@DriftDatabase(
  tables: [CachedMessages, SessionCacheStates, HomeBootstrapCaches],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openDatabase());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onUpgrade: (migrator, from, to) async {
        if (from < 2) {
          await migrator.createTable(homeBootstrapCaches);
        }
      },
      beforeOpen: (_) async {
        for (final statement in _indexStatements) {
          await customStatement(statement);
        }
      },
    );
  }
}

QueryExecutor _openDatabase() {
  return driftDatabase(
    name: 'my_resp_cache',
    web: DriftWebOptions(
      sqlite3Wasm: Uri.parse('sqlite3.wasm'),
      driftWorker: Uri.parse('drift_worker.js'),
    ),
  );
}

const _indexStatements = [
  '''
CREATE INDEX IF NOT EXISTS cached_messages_session_created_time
ON cached_messages (account_user_id, session_type, session_id, created_time ASC)
''',
  '''
CREATE INDEX IF NOT EXISTS cached_messages_session_msg_id
ON cached_messages (account_user_id, session_type, session_id, msg_id ASC)
''',
  '''
CREATE INDEX IF NOT EXISTS cached_messages_session_payload_created_time
ON cached_messages (
  account_user_id,
  session_type,
  session_id,
  payload_type,
  created_time ASC
)
''',
  '''
CREATE INDEX IF NOT EXISTS session_cache_states_account
ON session_cache_states (account_user_id)
''',
];
