import 'dart:convert';

import 'package:drift/drift.dart';

import '../bootstrap_data.dart';
import '../json_utils.dart';
import '../models.dart';
import 'app_database.dart';

class HomeCacheStore {
  HomeCacheStore(this._db, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _now;

  Future<BootstrapData?> getBootstrap({required int accountUserId}) async {
    final row =
        await (_db.select(_db.homeBootstrapCaches)
              ..where((item) => item.accountUserId.equals(accountUserId)))
            .getSingleOrNull();
    if (row == null) return null;
    return _BootstrapSnapshot.tryDecode(row.snapshotJson);
  }

  Future<bool> hasBootstrap({required int accountUserId}) async {
    final query = _db.selectOnly(_db.homeBootstrapCaches)
      ..addColumns([_db.homeBootstrapCaches.accountUserId])
      ..where(_db.homeBootstrapCaches.accountUserId.equals(accountUserId))
      ..limit(1);
    final row = await query.getSingleOrNull();
    return row != null;
  }

  Future<void> putBootstrap({
    required int accountUserId,
    required BootstrapData data,
  }) async {
    final snapshot = _BootstrapSnapshot.fromBootstrap(data);
    await _db
        .into(_db.homeBootstrapCaches)
        .insertOnConflictUpdate(
          HomeBootstrapCachesCompanion.insert(
            accountUserId: Value(accountUserId),
            snapshotJson: jsonEncode(snapshot.toJson()),
            cachedAt: _now().millisecondsSinceEpoch,
          ),
        );
  }

  Future<void> deleteAccount(int accountUserId) async {
    await (_db.delete(
      _db.homeBootstrapCaches,
    )..where((row) => row.accountUserId.equals(accountUserId))).go();
  }
}

class _BootstrapSnapshot {
  const _BootstrapSnapshot({
    required this.currentUser,
    required this.contacts,
    required this.groups,
    required this.contactDirectory,
    required this.threads,
  });

  final UserInfo? currentUser;
  final ContactsResponse contacts;
  final GroupsResponse groups;
  final Map<int, ContactProfile> contactDirectory;
  final List<ChatThread> threads;

  factory _BootstrapSnapshot.fromBootstrap(BootstrapData data) {
    return _BootstrapSnapshot(
      currentUser: data.currentUser,
      contacts: data.contacts,
      groups: data.groups,
      contactDirectory: data.contactDirectory,
      threads: data.threads,
    );
  }

  BootstrapData toBootstrap() {
    return BootstrapData(
      currentUser: currentUser,
      contacts: contacts,
      groups: groups,
      contactDirectory: Map.unmodifiable(contactDirectory),
      threads: List.unmodifiable(threads),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'currentUser': currentUser?.toJson(),
      'contacts': contacts.toJson(),
      'groups': groups.toJson(),
      'contactDirectory': [
        for (final profile in contactDirectory.values) profile.toJson(),
      ],
      'threads': [for (final thread in threads) thread.toJson()],
    };
  }

  static BootstrapData? tryDecode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final object = decoded.map(
        (key, value) => MapEntry(key.toString(), value as Object?),
      );
      return _BootstrapSnapshot(
        currentUser: object['currentUser'] == null
            ? null
            : UserInfo.fromJson(asObject(object['currentUser'])),
        contacts: ContactsResponse.fromJson(asObject(object['contacts'])),
        groups: GroupsResponse.fromJson(asObject(object['groups'])),
        contactDirectory: Map.unmodifiable({
          for (final profile in asList(
            object['contactDirectory'],
            (item) => ContactProfile.fromJson(asObject(item)),
          ))
            profile.userId: profile,
        }),
        threads: asList(
          object['threads'],
          (item) => ChatThread.fromJson(asObject(item)),
        ),
      ).toBootstrap();
    } catch (_) {
      return null;
    }
  }
}
