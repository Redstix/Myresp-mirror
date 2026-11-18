import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';

import 'local/chat_backup_store.dart';
import 'session_store.dart';

const chatBackupFormat = 'my_resp.chat-backup';
const chatBackupFormatVersion = 1;
const chatBackupExtension = 'respbackup';

typedef ChatBackupProgressCallback =
    void Function(String label, double progress);

class ChatBackupService {
  ChatBackupService({
    required ChatBackupStore store,
    required SessionStore sessionStore,
    DateTime Function()? now,
  }) : _store = store,
       _sessionStore = sessionStore,
       _now = now ?? DateTime.now;

  final ChatBackupStore _store;
  final SessionStore _sessionStore;
  final DateTime Function() _now;

  Future<ChatBackupExport> exportAccount({
    required int accountUserId,
    ChatBackupProgressCallback? onProgress,
  }) async {
    if (accountUserId <= 0) {
      throw const ChatBackupException('当前账号无效，无法导出');
    }
    onProgress?.call('正在读取本地聊天记录', 0.08);
    final account = await _sessionStore.loadAccount(accountUserId);
    final snapshot = await _store.readAccount(accountUserId);
    final selectedSessionKey = await _sessionStore.loadSelectedSessionKey();
    final createdAt = _now();
    final profile = ChatBackupAccountProfile(
      userId: accountUserId,
      displayName: account?.displayName ?? '',
      schoolName: account?.schoolName ?? '',
      avatarUrl: account?.avatarUrl ?? '',
      updatedAt: account?.updatedAt ?? createdAt.millisecondsSinceEpoch,
    );
    onProgress?.call('正在生成备份文件', 0.28);
    final encoded = ChatBackupCodec.encode(
      profile: profile,
      createdAt: createdAt.millisecondsSinceEpoch,
      selectedSessionKey: selectedSessionKey ?? '',
      snapshot: snapshot,
      onProgress: (value) {
        onProgress?.call('正在压缩聊天记录', 0.28 + value * 0.64);
      },
    );
    onProgress?.call('备份文件已生成', 1);
    return ChatBackupExport(
      bytes: encoded.bytes,
      manifest: encoded.manifest,
      fileName: _fileName(profile.userId, createdAt),
    );
  }

  ChatBackupInspection inspect(Uint8List bytes) {
    final manifest = ChatBackupCodec.inspect(bytes);
    return ChatBackupInspection(manifest: manifest);
  }

  Future<ChatBackupImportResult> importBackup({
    required Uint8List bytes,
    bool makeCurrent = false,
    ChatBackupProgressCallback? onProgress,
  }) async {
    onProgress?.call('正在校验备份文件', 0.08);
    final decoded = ChatBackupCodec.decode(
      bytes,
      onProgress: (value) {
        onProgress?.call('正在读取聊天记录', 0.08 + value * 0.48);
      },
    );
    final profile = decoded.manifest.account;
    onProgress?.call('正在合并本地聊天记录', 0.62);
    final merge = await _store.mergeAccount(
      accountUserId: profile.userId,
      snapshot: decoded.snapshot,
    );
    final account = await _sessionStore.restoreBackupAccount(
      userId: profile.userId,
      displayName: profile.displayName,
      schoolName: profile.schoolName,
      avatarUrl: profile.avatarUrl,
      profileUpdatedAt: profile.updatedAt,
      makeCurrent: makeCurrent,
    );
    final selectedSessionKey = decoded.manifest.selectedSessionKey.trim();
    if (selectedSessionKey.isNotEmpty) {
      await _sessionStore.saveSelectedSessionKeyForUser(
        profile.userId,
        selectedSessionKey,
      );
    }
    onProgress?.call('聊天记录已恢复', 1);
    return ChatBackupImportResult(
      account: account,
      manifest: decoded.manifest,
      importedMessages: merge.importedMessages,
      totalBackupMessages: merge.totalBackupMessages,
    );
  }

  String _fileName(int userId, DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    final stamp =
        '${time.year}${two(time.month)}${two(time.day)}_'
        '${two(time.hour)}${two(time.minute)}${two(time.second)}';
    return '响应_${userId}_$stamp.$chatBackupExtension';
  }
}

class ChatBackupCodec {
  const ChatBackupCodec._();

  static const _manifestName = 'manifest.json';
  static const _homeName = 'bootstrap.json';
  static const _statesName = 'session_states.json';
  static const _messageChunkSize = 2000;
  static const _maxCompressedBytes = 512 * 1024 * 1024;
  static const _maxUncompressedBytes = 2 * 1024 * 1024 * 1024;

  static ChatBackupEncoded encode({
    required ChatBackupAccountProfile profile,
    required int createdAt,
    required String selectedSessionKey,
    required ChatBackupDatabaseSnapshot snapshot,
    void Function(double progress)? onProgress,
  }) {
    final output = OutputMemoryStream();
    final encoder = ZipEncoder()..startEncode(output);
    final entries = <ChatBackupEntryDigest>[];
    final messageChunks = <String>[];

    void addEntry(String name, String content, {int rows = 0}) {
      final bytes = Uint8List.fromList(utf8.encode(content));
      entries.add(
        ChatBackupEntryDigest(
          name: name,
          size: bytes.length,
          sha256: sha256.convert(bytes).toString(),
          rows: rows,
        ),
      );
      encoder.add(ArchiveFile.bytes(name, bytes));
    }

    final home = snapshot.home;
    if (home != null) {
      addEntry(_homeName, jsonEncode(home.toJson()));
    }
    addEntry(
      _statesName,
      jsonEncode([for (final state in snapshot.sessionStates) state.toJson()]),
      rows: snapshot.sessionStates.length,
    );

    final messages = snapshot.messages;
    final totalChunks = messages.isEmpty
        ? 0
        : (messages.length / _messageChunkSize).ceil();
    for (var chunkIndex = 0; chunkIndex < totalChunks; chunkIndex += 1) {
      final start = chunkIndex * _messageChunkSize;
      final end = (start + _messageChunkSize).clamp(0, messages.length);
      final chunk = messages.sublist(start, end);
      final name =
          'messages/${(chunkIndex + 1).toString().padLeft(6, '0')}.jsonl';
      final content = chunk.map((item) => jsonEncode(item.toJson())).join('\n');
      addEntry(name, content, rows: chunk.length);
      messageChunks.add(name);
      onProgress?.call((chunkIndex + 1) / (totalChunks == 0 ? 1 : totalChunks));
    }

    final sessionKeys = _threadSessionKeys(home?.snapshotJson ?? '');
    final fullyCachedKeys = {
      for (final state in snapshot.sessionStates)
        if (state.reachedHistoryStart)
          '${state.sessionType}:${state.sessionId}',
    };
    final incompleteSessionKeys = sessionKeys
        .where((key) => !fullyCachedKeys.contains(key))
        .toList(growable: false);
    final manifest = ChatBackupManifest(
      format: chatBackupFormat,
      version: chatBackupFormatVersion,
      createdAt: createdAt,
      account: profile,
      selectedSessionKey: selectedSessionKey,
      messageCount: messages.length,
      sessionCount: sessionKeys.length,
      fullyCachedSessionCount: sessionKeys
          .where(fullyCachedKeys.contains)
          .length,
      incompleteSessionKeys: incompleteSessionKeys,
      homeIncluded: home != null,
      messageChunks: messageChunks,
      entries: entries,
    );
    encoder.add(
      ArchiveFile.string(_manifestName, jsonEncode(manifest.toJson())),
    );
    encoder.endEncode();
    return ChatBackupEncoded(
      bytes: Uint8List.fromList(output.getBytes()),
      manifest: manifest,
    );
  }

  static ChatBackupManifest inspect(Uint8List bytes) {
    final files = _openArchive(bytes);
    final manifestFile = files[_manifestName];
    if (manifestFile == null) {
      throw const ChatBackupException('备份文件缺少 manifest.json');
    }
    return _decodeManifest(manifestFile);
  }

  static ChatBackupDecoded decode(
    Uint8List bytes, {
    void Function(double progress)? onProgress,
  }) {
    final files = _openArchive(bytes);
    final manifestFile = files[_manifestName];
    if (manifestFile == null) {
      throw const ChatBackupException('备份文件缺少 manifest.json');
    }
    final manifest = _decodeManifest(manifestFile);
    final expectedNames = <String>{
      _manifestName,
      if (manifest.homeIncluded) _homeName,
      _statesName,
      ...manifest.messageChunks,
    };
    final unknown = files.keys.where((name) => !expectedNames.contains(name));
    if (unknown.isNotEmpty) {
      throw ChatBackupException('备份文件包含未知内容: ${unknown.first}');
    }

    final digestByName = {
      for (final digest in manifest.entries) digest.name: digest,
    };
    for (final name in expectedNames.where((name) => name != _manifestName)) {
      final file = files[name];
      final digest = digestByName[name];
      if (file == null || digest == null) {
        throw ChatBackupException('备份文件缺少必要内容: $name');
      }
      final content = file.readBytes() ?? Uint8List(0);
      if (content.length != digest.size ||
          sha256.convert(content).toString() != digest.sha256) {
        throw ChatBackupException('备份内容校验失败: $name');
      }
    }

    ChatBackupHomeRecord? home;
    if (manifest.homeIncluded) {
      home = ChatBackupHomeRecord.fromJson(
        _jsonObject(jsonDecode(_utf8File(files[_homeName]!, _homeName))),
      );
    }
    final statesDecoded = jsonDecode(
      _utf8File(files[_statesName]!, _statesName),
    );
    if (statesDecoded is! List) {
      throw const ChatBackupException('会话缓存状态格式错误');
    }
    final states = statesDecoded
        .map((item) => ChatBackupSessionStateRecord.fromJson(_jsonObject(item)))
        .toList(growable: false);

    final messages = <ChatBackupMessageRecord>[];
    for (var index = 0; index < manifest.messageChunks.length; index += 1) {
      final name = manifest.messageChunks[index];
      final content = _utf8File(files[name]!, name).trim();
      if (content.isNotEmpty) {
        for (final line in const LineSplitter().convert(content)) {
          final record = ChatBackupMessageRecord.fromJson(
            _jsonObject(jsonDecode(line)),
          );
          if (record.sessionId <= 0 ||
              record.sessionType.isEmpty ||
              record.messageKey.isEmpty) {
            throw ChatBackupException('消息记录格式错误: $name');
          }
          messages.add(record);
        }
      }
      onProgress?.call(
        (index + 1) /
            (manifest.messageChunks.isEmpty
                ? 1
                : manifest.messageChunks.length),
      );
    }
    if (messages.length != manifest.messageCount) {
      throw const ChatBackupException('备份消息数量与清单不一致');
    }
    return ChatBackupDecoded(
      manifest: manifest,
      snapshot: ChatBackupDatabaseSnapshot(
        messages: messages,
        sessionStates: states,
        home: home,
      ),
    );
  }

  static Map<String, ArchiveFile> _openArchive(Uint8List bytes) {
    if (bytes.isEmpty) throw const ChatBackupException('备份文件为空');
    if (bytes.length > _maxCompressedBytes) {
      throw const ChatBackupException('备份文件过大');
    }
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes, verify: true);
    } catch (_) {
      throw const ChatBackupException('备份文件损坏或不是有效的 ZIP 文件');
    }
    final files = <String, ArchiveFile>{};
    var totalSize = 0;
    for (final file in archive) {
      if (!file.isFile) continue;
      final name = file.name.replaceAll('\\', '/');
      if (name.startsWith('/') || name.contains('../')) {
        throw const ChatBackupException('备份文件包含非法路径');
      }
      totalSize += file.size;
      if (totalSize > _maxUncompressedBytes) {
        throw const ChatBackupException('备份解压后内容过大');
      }
      if (files.containsKey(name)) {
        throw ChatBackupException('备份文件包含重复内容: $name');
      }
      files[name] = file;
    }
    return files;
  }

  static ChatBackupManifest _decodeManifest(ArchiveFile file) {
    final manifest = ChatBackupManifest.fromJson(
      _jsonObject(jsonDecode(_utf8File(file, _manifestName))),
    );
    if (manifest.format != chatBackupFormat) {
      throw const ChatBackupException('不是“响应”聊天记录备份');
    }
    if (manifest.version != chatBackupFormatVersion) {
      throw ChatBackupException('暂不支持备份格式版本 ${manifest.version}');
    }
    if (manifest.account.userId <= 0) {
      throw const ChatBackupException('备份账号信息无效');
    }
    return manifest;
  }

  static String _utf8File(ArchiveFile file, String name) {
    try {
      return utf8.decode(file.readBytes() ?? Uint8List(0));
    } catch (_) {
      throw ChatBackupException('备份内容不是有效 UTF-8: $name');
    }
  }

  static List<String> _threadSessionKeys(String snapshotJson) {
    if (snapshotJson.trim().isEmpty) return const [];
    try {
      final decoded = jsonDecode(snapshotJson);
      final object = _jsonObject(decoded);
      final threads = object['threads'];
      if (threads is! List) return const [];
      final keys = <String>{};
      for (final item in threads) {
        final thread = _jsonObject(item);
        final session = _jsonObject(thread['session']);
        final id = _int(session['id']);
        final type = session['type']?.toString() ?? '';
        if (id > 0 && type.isNotEmpty) keys.add('$type:$id');
      }
      return keys.toList(growable: false);
    } catch (_) {
      return const [];
    }
  }
}

class ChatBackupManifest {
  const ChatBackupManifest({
    required this.format,
    required this.version,
    required this.createdAt,
    required this.account,
    required this.selectedSessionKey,
    required this.messageCount,
    required this.sessionCount,
    required this.fullyCachedSessionCount,
    required this.incompleteSessionKeys,
    required this.homeIncluded,
    required this.messageChunks,
    required this.entries,
  });

  factory ChatBackupManifest.fromJson(Map<String, Object?> json) {
    return ChatBackupManifest(
      format: json['format']?.toString() ?? '',
      version: _int(json['version']),
      createdAt: _int(json['createdAt']),
      account: ChatBackupAccountProfile.fromJson(_jsonObject(json['account'])),
      selectedSessionKey: json['selectedSessionKey']?.toString() ?? '',
      messageCount: _int(json['messageCount']),
      sessionCount: _int(json['sessionCount']),
      fullyCachedSessionCount: _int(json['fullyCachedSessionCount']),
      incompleteSessionKeys: _stringList(json['incompleteSessionKeys']),
      homeIncluded: _bool(json['homeIncluded']),
      messageChunks: _stringList(json['messageChunks']),
      entries: _objectList(
        json['entries'],
      ).map(ChatBackupEntryDigest.fromJson).toList(growable: false),
    );
  }

  final String format;
  final int version;
  final int createdAt;
  final ChatBackupAccountProfile account;
  final String selectedSessionKey;
  final int messageCount;
  final int sessionCount;
  final int fullyCachedSessionCount;
  final List<String> incompleteSessionKeys;
  final bool homeIncluded;
  final List<String> messageChunks;
  final List<ChatBackupEntryDigest> entries;

  bool get isComplete =>
      sessionCount > 0 && fullyCachedSessionCount >= sessionCount;

  DateTime? get createdDate =>
      createdAt <= 0 ? null : DateTime.fromMillisecondsSinceEpoch(createdAt);

  Map<String, Object?> toJson() => {
    'format': format,
    'version': version,
    'createdAt': createdAt,
    'account': account.toJson(),
    'selectedSessionKey': selectedSessionKey,
    'messageCount': messageCount,
    'sessionCount': sessionCount,
    'fullyCachedSessionCount': fullyCachedSessionCount,
    'incompleteSessionKeys': incompleteSessionKeys,
    'homeIncluded': homeIncluded,
    'messageChunks': messageChunks,
    'entries': [for (final entry in entries) entry.toJson()],
  };
}

class ChatBackupAccountProfile {
  const ChatBackupAccountProfile({
    required this.userId,
    required this.displayName,
    required this.schoolName,
    required this.avatarUrl,
    required this.updatedAt,
  });

  factory ChatBackupAccountProfile.fromJson(Map<String, Object?> json) {
    return ChatBackupAccountProfile(
      userId: _int(json['userId']),
      displayName: json['displayName']?.toString() ?? '',
      schoolName: json['schoolName']?.toString() ?? '',
      avatarUrl: json['avatarUrl']?.toString() ?? '',
      updatedAt: _int(json['updatedAt']),
    );
  }

  final int userId;
  final String displayName;
  final String schoolName;
  final String avatarUrl;
  final int updatedAt;

  String get title =>
      displayName.trim().isEmpty ? '用户 $userId' : displayName.trim();

  Map<String, Object?> toJson() => {
    'userId': userId,
    'displayName': displayName,
    'schoolName': schoolName,
    'avatarUrl': avatarUrl,
    'updatedAt': updatedAt,
  };
}

class ChatBackupEntryDigest {
  const ChatBackupEntryDigest({
    required this.name,
    required this.size,
    required this.sha256,
    required this.rows,
  });

  factory ChatBackupEntryDigest.fromJson(Map<String, Object?> json) {
    return ChatBackupEntryDigest(
      name: json['name']?.toString() ?? '',
      size: _int(json['size']),
      sha256: json['sha256']?.toString() ?? '',
      rows: _int(json['rows']),
    );
  }

  final String name;
  final int size;
  final String sha256;
  final int rows;

  Map<String, Object?> toJson() => {
    'name': name,
    'size': size,
    'sha256': sha256,
    'rows': rows,
  };
}

class ChatBackupEncoded {
  const ChatBackupEncoded({required this.bytes, required this.manifest});

  final Uint8List bytes;
  final ChatBackupManifest manifest;
}

class ChatBackupDecoded {
  const ChatBackupDecoded({required this.manifest, required this.snapshot});

  final ChatBackupManifest manifest;
  final ChatBackupDatabaseSnapshot snapshot;
}

class ChatBackupExport {
  const ChatBackupExport({
    required this.bytes,
    required this.manifest,
    required this.fileName,
  });

  final Uint8List bytes;
  final ChatBackupManifest manifest;
  final String fileName;
}

class ChatBackupInspection {
  const ChatBackupInspection({required this.manifest});

  final ChatBackupManifest manifest;
}

class ChatBackupImportResult {
  const ChatBackupImportResult({
    required this.account,
    required this.manifest,
    required this.importedMessages,
    required this.totalBackupMessages,
  });

  final SavedAccount account;
  final ChatBackupManifest manifest;
  final int importedMessages;
  final int totalBackupMessages;
}

class ChatBackupException implements Exception {
  const ChatBackupException(this.message);

  final String message;

  @override
  String toString() => message;
}

Map<String, Object?> _jsonObject(Object? value) {
  if (value is! Map) throw const ChatBackupException('备份 JSON 结构错误');
  return value.map((key, value) => MapEntry(key.toString(), value));
}

List<Map<String, Object?>> _objectList(Object? value) {
  if (value is! List) return const [];
  return value.map(_jsonObject).toList(growable: false);
}

List<String> _stringList(Object? value) {
  if (value is! List) return const [];
  return value.map((item) => item.toString()).toList(growable: false);
}

int _int(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

bool _bool(Object? value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  return value?.toString().toLowerCase() == 'true';
}
