import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/auth_session.dart';

class SessionStore {
  static const _legacyJwtKey = 'auth.jwt';
  static const _accountsKey = 'auth.accounts';
  static const _currentUserIdKey = 'auth.currentUserId';
  static const _legacySelectedSessionKey = 'chat.selectedSession';

  Future<String?> loadJwt() async {
    final prefs = await SharedPreferences.getInstance();
    final accounts = await _loadAccountsMap(prefs);
    final currentUserId = prefs.getInt(_currentUserIdKey);
    final current = currentUserId == null ? null : accounts[currentUserId];
    if (current != null && current.jwt.trim().isNotEmpty) {
      return current.jwt;
    }
    return null;
  }

  Future<List<SavedAccount>> loadAccounts() async {
    final prefs = await SharedPreferences.getInstance();
    final accounts = (await _loadAccountsMap(prefs)).values.toList();
    final currentUserId = prefs.getInt(_currentUserIdKey);
    accounts.sort((a, b) {
      if (a.userId == currentUserId) return -1;
      if (b.userId == currentUserId) return 1;
      final timeCompare = b.updatedAt.compareTo(a.updatedAt);
      if (timeCompare != 0) return timeCompare;
      return a.userId.compareTo(b.userId);
    });
    return List.unmodifiable(accounts);
  }

  Future<SavedAccount?> loadAccount(int userId) async {
    if (userId <= 0) return null;
    final prefs = await SharedPreferences.getInstance();
    return (await _loadAccountsMap(prefs))[userId];
  }

  Future<SavedAccount?> loadCurrentAccount() async {
    final prefs = await SharedPreferences.getInstance();
    final currentUserId = prefs.getInt(_currentUserIdKey);
    if (currentUserId == null) return null;
    return (await _loadAccountsMap(prefs))[currentUserId];
  }

  Future<void> saveJwt(String jwt) async {
    final token = jwt.trim();
    final session = AuthSession.fromJwt(token);
    final prefs = await SharedPreferences.getInstance();
    final accounts = await _loadAccountsMap(prefs);
    final previous = accounts[session.userId];
    final account = (previous ?? SavedAccount(userId: session.userId)).copyWith(
      jwt: token,
      updatedAt: _now(),
    );
    accounts[session.userId] = account;
    await _saveAccountsMap(prefs, accounts);
    await _setCurrentAccount(prefs, account);
  }

  Future<SavedAccount> restoreBackupAccount({
    required int userId,
    required String displayName,
    required String schoolName,
    required String avatarUrl,
    required int profileUpdatedAt,
    bool makeCurrent = false,
  }) async {
    if (userId <= 0) {
      throw ArgumentError.value(userId, 'userId', '必须为正整数');
    }
    final prefs = await SharedPreferences.getInstance();
    final accounts = await _loadAccountsMap(prefs);
    final existing = accounts[userId];
    final preferBackupProfile =
        existing == null || profileUpdatedAt >= existing.updatedAt;
    final jwt = existing?.jwt.trim().isNotEmpty == true
        ? existing!.jwt
        : _backupJwt(userId);
    final account = SavedAccount(
      userId: userId,
      jwt: jwt,
      displayName: preferBackupProfile ? displayName : existing.displayName,
      schoolName: preferBackupProfile ? schoolName : existing.schoolName,
      avatarUrl: preferBackupProfile ? avatarUrl : existing.avatarUrl,
      updatedAt: _nonZeroMax(existing?.updatedAt ?? 0, profileUpdatedAt),
    );
    accounts[userId] = account;
    await _saveAccountsMap(prefs, accounts);
    if (makeCurrent) await _setCurrentAccount(prefs, account);
    return account;
  }

  Future<void> setCurrentUserId(int userId) async {
    if (userId <= 0) return;
    final prefs = await SharedPreferences.getInstance();
    final account = (await _loadAccountsMap(prefs))[userId];
    if (account == null) return;
    await _setCurrentAccount(prefs, account);
  }

  Future<void> updateCurrentAccountProfile({
    String? displayName,
    String? schoolName,
    String? avatarUrl,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final currentUserId = prefs.getInt(_currentUserIdKey);
    if (currentUserId == null) return;
    final accounts = await _loadAccountsMap(prefs);
    final current = accounts[currentUserId];
    if (current == null) return;
    accounts[currentUserId] = current.copyWith(
      displayName: displayName,
      schoolName: schoolName,
      avatarUrl: avatarUrl,
      updatedAt: _now(),
    );
    await _saveAccountsMap(prefs, accounts);
  }

  Future<void> clearJwt() async {
    final prefs = await SharedPreferences.getInstance();
    final currentUserId = prefs.getInt(_currentUserIdKey);
    final accounts = await _loadAccountsMap(prefs);
    if (currentUserId != null) {
      accounts.remove(currentUserId);
    }
    if (accounts.isEmpty) {
      await prefs.remove(_accountsKey);
    } else {
      await _saveAccountsMap(prefs, accounts);
    }
    await prefs.remove(_currentUserIdKey);
    await prefs.remove(_legacyJwtKey);
  }

  Future<String?> loadSelectedSessionKey() async {
    final prefs = await SharedPreferences.getInstance();
    final currentUserId = prefs.getInt(_currentUserIdKey);
    if (currentUserId == null) {
      return prefs.getString(_legacySelectedSessionKey);
    }
    return prefs.getString(_selectedSessionKeyFor(currentUserId)) ??
        prefs.getString(_legacySelectedSessionKey);
  }

  Future<void> saveSelectedSessionKey(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final currentUserId = prefs.getInt(_currentUserIdKey);
    if (currentUserId == null) {
      await prefs.setString(_legacySelectedSessionKey, key);
      return;
    }
    await prefs.setString(_selectedSessionKeyFor(currentUserId), key);
  }

  Future<void> saveSelectedSessionKeyForUser(int userId, String key) async {
    if (userId <= 0 || key.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_selectedSessionKeyFor(userId), key.trim());
  }

  Future<Map<int, SavedAccount>> _loadAccountsMap(
    SharedPreferences prefs,
  ) async {
    final accounts = <int, SavedAccount>{};
    final raw = prefs.getString(_accountsKey);
    if (raw != null && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          for (final value in decoded.values) {
            final account = SavedAccount.fromJson(_asObject(value));
            if (account != null && account.jwt.trim().isNotEmpty) {
              accounts[account.userId] = account;
            }
          }
        }
      } catch (_) {
        // Ignore corrupt account snapshots; the legacy token below can still
        // recover older installs.
      }
    }

    final legacyJwt = prefs.getString(_legacyJwtKey)?.trim();
    if (legacyJwt != null && legacyJwt.isNotEmpty) {
      try {
        final session = AuthSession.fromJwt(legacyJwt);
        accounts.putIfAbsent(
          session.userId,
          () => SavedAccount(
            userId: session.userId,
            jwt: legacyJwt,
            updatedAt: _now(),
          ),
        );
        if (prefs.getInt(_currentUserIdKey) == null) {
          await prefs.setInt(_currentUserIdKey, session.userId);
        }
        await _saveAccountsMap(prefs, accounts);
      } catch (_) {
        await prefs.remove(_legacyJwtKey);
      }
    }

    return accounts;
  }

  Future<void> _saveAccountsMap(
    SharedPreferences prefs,
    Map<int, SavedAccount> accounts,
  ) async {
    await prefs.setString(
      _accountsKey,
      jsonEncode({
        for (final entry in accounts.entries)
          entry.key.toString(): entry.value.toJson(),
      }),
    );
  }

  Future<void> _setCurrentAccount(
    SharedPreferences prefs,
    SavedAccount account,
  ) async {
    await prefs.setInt(_currentUserIdKey, account.userId);
    await prefs.setString(_legacyJwtKey, account.jwt);
  }

  static String _selectedSessionKeyFor(int userId) {
    return 'chat.selectedSession.$userId';
  }

  static int _now() => DateTime.now().millisecondsSinceEpoch;

  static int _nonZeroMax(int a, int b) {
    if (a <= 0) return b;
    if (b <= 0) return a;
    return a > b ? a : b;
  }

  static String _backupJwt(int userId) {
    String encode(Map<String, Object?> value) {
      return base64Url
          .encode(utf8.encode(jsonEncode(value)))
          .replaceAll('=', '');
    }

    final issuedAt = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final header = encode({'alg': 'HS256', 'typ': 'JWT'});
    final payload = encode({
      'uid': userId,
      'did': 'resp-backup-$userId',
      'resp_backup': true,
      'iat': issuedAt,
    });
    final invalidSignature = base64Url
        .encode(utf8.encode('resp-backup-invalid-signature'))
        .replaceAll('=', '');
    return '$header.$payload.$invalidSignature';
  }
}

class SavedAccount {
  const SavedAccount({
    required this.userId,
    this.jwt = '',
    this.displayName = '',
    this.schoolName = '',
    this.avatarUrl = '',
    this.updatedAt = 0,
  });

  final int userId;
  final String jwt;
  final String displayName;
  final String schoolName;
  final String avatarUrl;
  final int updatedAt;

  String get title {
    final name = displayName.trim();
    return name.isEmpty ? '用户 $userId' : name;
  }

  String get subtitle {
    final school = schoolName.trim();
    if (school.isEmpty) return '用户ID $userId';
    return '$school · 用户ID $userId';
  }

  SavedAccount copyWith({
    String? jwt,
    String? displayName,
    String? schoolName,
    String? avatarUrl,
    int? updatedAt,
  }) {
    return SavedAccount(
      userId: userId,
      jwt: jwt ?? this.jwt,
      displayName: displayName ?? this.displayName,
      schoolName: schoolName ?? this.schoolName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'userId': userId,
      'jwt': jwt,
      'displayName': displayName,
      'schoolName': schoolName,
      'avatarUrl': avatarUrl,
      'updatedAt': updatedAt,
    };
  }

  static SavedAccount? fromJson(Map<String, Object?> json) {
    final userId = _asInt(json['userId']);
    if (userId <= 0) return null;
    return SavedAccount(
      userId: userId,
      jwt: _asString(json['jwt']),
      displayName: _asString(json['displayName']),
      schoolName: _asString(json['schoolName']),
      avatarUrl: _asString(json['avatarUrl']),
      updatedAt: _asInt(json['updatedAt']),
    );
  }
}

Map<String, Object?> _asObject(Object? value) {
  if (value is Map) {
    return value.map((key, value) => MapEntry(key.toString(), value));
  }
  return const {};
}

String _asString(Object? value) {
  if (value == null) return '';
  return value.toString();
}

int _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}
