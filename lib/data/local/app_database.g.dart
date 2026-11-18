// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $CachedMessagesTable extends CachedMessages
    with TableInfo<$CachedMessagesTable, CachedMessage> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedMessagesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _accountUserIdMeta = const VerificationMeta(
    'accountUserId',
  );
  @override
  late final GeneratedColumn<int> accountUserId = GeneratedColumn<int>(
    'account_user_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sessionTypeMeta = const VerificationMeta(
    'sessionType',
  );
  @override
  late final GeneratedColumn<String> sessionType = GeneratedColumn<String>(
    'session_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<int> sessionId = GeneratedColumn<int>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _messageKeyMeta = const VerificationMeta(
    'messageKey',
  );
  @override
  late final GeneratedColumn<String> messageKey = GeneratedColumn<String>(
    'message_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _msgIdMeta = const VerificationMeta('msgId');
  @override
  late final GeneratedColumn<int> msgId = GeneratedColumn<int>(
    'msg_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tokenMeta = const VerificationMeta('token');
  @override
  late final GeneratedColumn<String> token = GeneratedColumn<String>(
    'token',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadTypeMeta = const VerificationMeta(
    'payloadType',
  );
  @override
  late final GeneratedColumn<String> payloadType = GeneratedColumn<String>(
    'payload_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fromIdMeta = const VerificationMeta('fromId');
  @override
  late final GeneratedColumn<int> fromId = GeneratedColumn<int>(
    'from_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _fromNameMeta = const VerificationMeta(
    'fromName',
  );
  @override
  late final GeneratedColumn<String> fromName = GeneratedColumn<String>(
    'from_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _toIdMeta = const VerificationMeta('toId');
  @override
  late final GeneratedColumn<int> toId = GeneratedColumn<int>(
    'to_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _contentMeta = const VerificationMeta(
    'content',
  );
  @override
  late final GeneratedColumn<String> content = GeneratedColumn<String>(
    'content',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _quoteMeta = const VerificationMeta('quote');
  @override
  late final GeneratedColumn<String> quote = GeneratedColumn<String>(
    'quote',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdTimeMeta = const VerificationMeta(
    'createdTime',
  );
  @override
  late final GeneratedColumn<int> createdTime = GeneratedColumn<int>(
    'created_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _extendMeta = const VerificationMeta('extend');
  @override
  late final GeneratedColumn<String> extend = GeneratedColumn<String>(
    'extend',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sendTimeMeta = const VerificationMeta(
    'sendTime',
  );
  @override
  late final GeneratedColumn<int> sendTime = GeneratedColumn<int>(
    'send_time',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _flagMeta = const VerificationMeta('flag');
  @override
  late final GeneratedColumn<int> flag = GeneratedColumn<int>(
    'flag',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _readMeta = const VerificationMeta('read');
  @override
  late final GeneratedColumn<bool> read = GeneratedColumn<bool>(
    'read',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("read" IN (0, 1))',
    ),
  );
  static const VerificationMeta _rawJsonMeta = const VerificationMeta(
    'rawJson',
  );
  @override
  late final GeneratedColumn<String> rawJson = GeneratedColumn<String>(
    'raw_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cachedAtMeta = const VerificationMeta(
    'cachedAt',
  );
  @override
  late final GeneratedColumn<int> cachedAt = GeneratedColumn<int>(
    'cached_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    accountUserId,
    sessionType,
    sessionId,
    messageKey,
    msgId,
    token,
    kind,
    payloadType,
    fromId,
    fromName,
    toId,
    content,
    quote,
    createdTime,
    status,
    extend,
    sendTime,
    flag,
    read,
    rawJson,
    cachedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_messages';
  @override
  VerificationContext validateIntegrity(
    Insertable<CachedMessage> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('account_user_id')) {
      context.handle(
        _accountUserIdMeta,
        accountUserId.isAcceptableOrUnknown(
          data['account_user_id']!,
          _accountUserIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_accountUserIdMeta);
    }
    if (data.containsKey('session_type')) {
      context.handle(
        _sessionTypeMeta,
        sessionType.isAcceptableOrUnknown(
          data['session_type']!,
          _sessionTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sessionTypeMeta);
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('message_key')) {
      context.handle(
        _messageKeyMeta,
        messageKey.isAcceptableOrUnknown(data['message_key']!, _messageKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_messageKeyMeta);
    }
    if (data.containsKey('msg_id')) {
      context.handle(
        _msgIdMeta,
        msgId.isAcceptableOrUnknown(data['msg_id']!, _msgIdMeta),
      );
    } else if (isInserting) {
      context.missing(_msgIdMeta);
    }
    if (data.containsKey('token')) {
      context.handle(
        _tokenMeta,
        token.isAcceptableOrUnknown(data['token']!, _tokenMeta),
      );
    } else if (isInserting) {
      context.missing(_tokenMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('payload_type')) {
      context.handle(
        _payloadTypeMeta,
        payloadType.isAcceptableOrUnknown(
          data['payload_type']!,
          _payloadTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadTypeMeta);
    }
    if (data.containsKey('from_id')) {
      context.handle(
        _fromIdMeta,
        fromId.isAcceptableOrUnknown(data['from_id']!, _fromIdMeta),
      );
    } else if (isInserting) {
      context.missing(_fromIdMeta);
    }
    if (data.containsKey('from_name')) {
      context.handle(
        _fromNameMeta,
        fromName.isAcceptableOrUnknown(data['from_name']!, _fromNameMeta),
      );
    } else if (isInserting) {
      context.missing(_fromNameMeta);
    }
    if (data.containsKey('to_id')) {
      context.handle(
        _toIdMeta,
        toId.isAcceptableOrUnknown(data['to_id']!, _toIdMeta),
      );
    } else if (isInserting) {
      context.missing(_toIdMeta);
    }
    if (data.containsKey('content')) {
      context.handle(
        _contentMeta,
        content.isAcceptableOrUnknown(data['content']!, _contentMeta),
      );
    } else if (isInserting) {
      context.missing(_contentMeta);
    }
    if (data.containsKey('quote')) {
      context.handle(
        _quoteMeta,
        quote.isAcceptableOrUnknown(data['quote']!, _quoteMeta),
      );
    } else if (isInserting) {
      context.missing(_quoteMeta);
    }
    if (data.containsKey('created_time')) {
      context.handle(
        _createdTimeMeta,
        createdTime.isAcceptableOrUnknown(
          data['created_time']!,
          _createdTimeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdTimeMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('extend')) {
      context.handle(
        _extendMeta,
        extend.isAcceptableOrUnknown(data['extend']!, _extendMeta),
      );
    } else if (isInserting) {
      context.missing(_extendMeta);
    }
    if (data.containsKey('send_time')) {
      context.handle(
        _sendTimeMeta,
        sendTime.isAcceptableOrUnknown(data['send_time']!, _sendTimeMeta),
      );
    } else if (isInserting) {
      context.missing(_sendTimeMeta);
    }
    if (data.containsKey('flag')) {
      context.handle(
        _flagMeta,
        flag.isAcceptableOrUnknown(data['flag']!, _flagMeta),
      );
    } else if (isInserting) {
      context.missing(_flagMeta);
    }
    if (data.containsKey('read')) {
      context.handle(
        _readMeta,
        read.isAcceptableOrUnknown(data['read']!, _readMeta),
      );
    } else if (isInserting) {
      context.missing(_readMeta);
    }
    if (data.containsKey('raw_json')) {
      context.handle(
        _rawJsonMeta,
        rawJson.isAcceptableOrUnknown(data['raw_json']!, _rawJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_rawJsonMeta);
    }
    if (data.containsKey('cached_at')) {
      context.handle(
        _cachedAtMeta,
        cachedAt.isAcceptableOrUnknown(data['cached_at']!, _cachedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_cachedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {
    accountUserId,
    sessionType,
    sessionId,
    messageKey,
  };
  @override
  CachedMessage map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedMessage(
      accountUserId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}account_user_id'],
      )!,
      sessionType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_type'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}session_id'],
      )!,
      messageKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}message_key'],
      )!,
      msgId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}msg_id'],
      )!,
      token: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}token'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      payloadType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_type'],
      )!,
      fromId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}from_id'],
      )!,
      fromName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}from_name'],
      )!,
      toId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}to_id'],
      )!,
      content: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content'],
      )!,
      quote: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quote'],
      )!,
      createdTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_time'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      extend: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}extend'],
      )!,
      sendTime: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}send_time'],
      )!,
      flag: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}flag'],
      )!,
      read: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}read'],
      )!,
      rawJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}raw_json'],
      )!,
      cachedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cached_at'],
      )!,
    );
  }

  @override
  $CachedMessagesTable createAlias(String alias) {
    return $CachedMessagesTable(attachedDatabase, alias);
  }
}

class CachedMessage extends DataClass implements Insertable<CachedMessage> {
  final int accountUserId;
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
  const CachedMessage({
    required this.accountUserId,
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
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['account_user_id'] = Variable<int>(accountUserId);
    map['session_type'] = Variable<String>(sessionType);
    map['session_id'] = Variable<int>(sessionId);
    map['message_key'] = Variable<String>(messageKey);
    map['msg_id'] = Variable<int>(msgId);
    map['token'] = Variable<String>(token);
    map['kind'] = Variable<String>(kind);
    map['payload_type'] = Variable<String>(payloadType);
    map['from_id'] = Variable<int>(fromId);
    map['from_name'] = Variable<String>(fromName);
    map['to_id'] = Variable<int>(toId);
    map['content'] = Variable<String>(content);
    map['quote'] = Variable<String>(quote);
    map['created_time'] = Variable<int>(createdTime);
    map['status'] = Variable<String>(status);
    map['extend'] = Variable<String>(extend);
    map['send_time'] = Variable<int>(sendTime);
    map['flag'] = Variable<int>(flag);
    map['read'] = Variable<bool>(read);
    map['raw_json'] = Variable<String>(rawJson);
    map['cached_at'] = Variable<int>(cachedAt);
    return map;
  }

  CachedMessagesCompanion toCompanion(bool nullToAbsent) {
    return CachedMessagesCompanion(
      accountUserId: Value(accountUserId),
      sessionType: Value(sessionType),
      sessionId: Value(sessionId),
      messageKey: Value(messageKey),
      msgId: Value(msgId),
      token: Value(token),
      kind: Value(kind),
      payloadType: Value(payloadType),
      fromId: Value(fromId),
      fromName: Value(fromName),
      toId: Value(toId),
      content: Value(content),
      quote: Value(quote),
      createdTime: Value(createdTime),
      status: Value(status),
      extend: Value(extend),
      sendTime: Value(sendTime),
      flag: Value(flag),
      read: Value(read),
      rawJson: Value(rawJson),
      cachedAt: Value(cachedAt),
    );
  }

  factory CachedMessage.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedMessage(
      accountUserId: serializer.fromJson<int>(json['accountUserId']),
      sessionType: serializer.fromJson<String>(json['sessionType']),
      sessionId: serializer.fromJson<int>(json['sessionId']),
      messageKey: serializer.fromJson<String>(json['messageKey']),
      msgId: serializer.fromJson<int>(json['msgId']),
      token: serializer.fromJson<String>(json['token']),
      kind: serializer.fromJson<String>(json['kind']),
      payloadType: serializer.fromJson<String>(json['payloadType']),
      fromId: serializer.fromJson<int>(json['fromId']),
      fromName: serializer.fromJson<String>(json['fromName']),
      toId: serializer.fromJson<int>(json['toId']),
      content: serializer.fromJson<String>(json['content']),
      quote: serializer.fromJson<String>(json['quote']),
      createdTime: serializer.fromJson<int>(json['createdTime']),
      status: serializer.fromJson<String>(json['status']),
      extend: serializer.fromJson<String>(json['extend']),
      sendTime: serializer.fromJson<int>(json['sendTime']),
      flag: serializer.fromJson<int>(json['flag']),
      read: serializer.fromJson<bool>(json['read']),
      rawJson: serializer.fromJson<String>(json['rawJson']),
      cachedAt: serializer.fromJson<int>(json['cachedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'accountUserId': serializer.toJson<int>(accountUserId),
      'sessionType': serializer.toJson<String>(sessionType),
      'sessionId': serializer.toJson<int>(sessionId),
      'messageKey': serializer.toJson<String>(messageKey),
      'msgId': serializer.toJson<int>(msgId),
      'token': serializer.toJson<String>(token),
      'kind': serializer.toJson<String>(kind),
      'payloadType': serializer.toJson<String>(payloadType),
      'fromId': serializer.toJson<int>(fromId),
      'fromName': serializer.toJson<String>(fromName),
      'toId': serializer.toJson<int>(toId),
      'content': serializer.toJson<String>(content),
      'quote': serializer.toJson<String>(quote),
      'createdTime': serializer.toJson<int>(createdTime),
      'status': serializer.toJson<String>(status),
      'extend': serializer.toJson<String>(extend),
      'sendTime': serializer.toJson<int>(sendTime),
      'flag': serializer.toJson<int>(flag),
      'read': serializer.toJson<bool>(read),
      'rawJson': serializer.toJson<String>(rawJson),
      'cachedAt': serializer.toJson<int>(cachedAt),
    };
  }

  CachedMessage copyWith({
    int? accountUserId,
    String? sessionType,
    int? sessionId,
    String? messageKey,
    int? msgId,
    String? token,
    String? kind,
    String? payloadType,
    int? fromId,
    String? fromName,
    int? toId,
    String? content,
    String? quote,
    int? createdTime,
    String? status,
    String? extend,
    int? sendTime,
    int? flag,
    bool? read,
    String? rawJson,
    int? cachedAt,
  }) => CachedMessage(
    accountUserId: accountUserId ?? this.accountUserId,
    sessionType: sessionType ?? this.sessionType,
    sessionId: sessionId ?? this.sessionId,
    messageKey: messageKey ?? this.messageKey,
    msgId: msgId ?? this.msgId,
    token: token ?? this.token,
    kind: kind ?? this.kind,
    payloadType: payloadType ?? this.payloadType,
    fromId: fromId ?? this.fromId,
    fromName: fromName ?? this.fromName,
    toId: toId ?? this.toId,
    content: content ?? this.content,
    quote: quote ?? this.quote,
    createdTime: createdTime ?? this.createdTime,
    status: status ?? this.status,
    extend: extend ?? this.extend,
    sendTime: sendTime ?? this.sendTime,
    flag: flag ?? this.flag,
    read: read ?? this.read,
    rawJson: rawJson ?? this.rawJson,
    cachedAt: cachedAt ?? this.cachedAt,
  );
  CachedMessage copyWithCompanion(CachedMessagesCompanion data) {
    return CachedMessage(
      accountUserId: data.accountUserId.present
          ? data.accountUserId.value
          : this.accountUserId,
      sessionType: data.sessionType.present
          ? data.sessionType.value
          : this.sessionType,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      messageKey: data.messageKey.present
          ? data.messageKey.value
          : this.messageKey,
      msgId: data.msgId.present ? data.msgId.value : this.msgId,
      token: data.token.present ? data.token.value : this.token,
      kind: data.kind.present ? data.kind.value : this.kind,
      payloadType: data.payloadType.present
          ? data.payloadType.value
          : this.payloadType,
      fromId: data.fromId.present ? data.fromId.value : this.fromId,
      fromName: data.fromName.present ? data.fromName.value : this.fromName,
      toId: data.toId.present ? data.toId.value : this.toId,
      content: data.content.present ? data.content.value : this.content,
      quote: data.quote.present ? data.quote.value : this.quote,
      createdTime: data.createdTime.present
          ? data.createdTime.value
          : this.createdTime,
      status: data.status.present ? data.status.value : this.status,
      extend: data.extend.present ? data.extend.value : this.extend,
      sendTime: data.sendTime.present ? data.sendTime.value : this.sendTime,
      flag: data.flag.present ? data.flag.value : this.flag,
      read: data.read.present ? data.read.value : this.read,
      rawJson: data.rawJson.present ? data.rawJson.value : this.rawJson,
      cachedAt: data.cachedAt.present ? data.cachedAt.value : this.cachedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedMessage(')
          ..write('accountUserId: $accountUserId, ')
          ..write('sessionType: $sessionType, ')
          ..write('sessionId: $sessionId, ')
          ..write('messageKey: $messageKey, ')
          ..write('msgId: $msgId, ')
          ..write('token: $token, ')
          ..write('kind: $kind, ')
          ..write('payloadType: $payloadType, ')
          ..write('fromId: $fromId, ')
          ..write('fromName: $fromName, ')
          ..write('toId: $toId, ')
          ..write('content: $content, ')
          ..write('quote: $quote, ')
          ..write('createdTime: $createdTime, ')
          ..write('status: $status, ')
          ..write('extend: $extend, ')
          ..write('sendTime: $sendTime, ')
          ..write('flag: $flag, ')
          ..write('read: $read, ')
          ..write('rawJson: $rawJson, ')
          ..write('cachedAt: $cachedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    accountUserId,
    sessionType,
    sessionId,
    messageKey,
    msgId,
    token,
    kind,
    payloadType,
    fromId,
    fromName,
    toId,
    content,
    quote,
    createdTime,
    status,
    extend,
    sendTime,
    flag,
    read,
    rawJson,
    cachedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedMessage &&
          other.accountUserId == this.accountUserId &&
          other.sessionType == this.sessionType &&
          other.sessionId == this.sessionId &&
          other.messageKey == this.messageKey &&
          other.msgId == this.msgId &&
          other.token == this.token &&
          other.kind == this.kind &&
          other.payloadType == this.payloadType &&
          other.fromId == this.fromId &&
          other.fromName == this.fromName &&
          other.toId == this.toId &&
          other.content == this.content &&
          other.quote == this.quote &&
          other.createdTime == this.createdTime &&
          other.status == this.status &&
          other.extend == this.extend &&
          other.sendTime == this.sendTime &&
          other.flag == this.flag &&
          other.read == this.read &&
          other.rawJson == this.rawJson &&
          other.cachedAt == this.cachedAt);
}

class CachedMessagesCompanion extends UpdateCompanion<CachedMessage> {
  final Value<int> accountUserId;
  final Value<String> sessionType;
  final Value<int> sessionId;
  final Value<String> messageKey;
  final Value<int> msgId;
  final Value<String> token;
  final Value<String> kind;
  final Value<String> payloadType;
  final Value<int> fromId;
  final Value<String> fromName;
  final Value<int> toId;
  final Value<String> content;
  final Value<String> quote;
  final Value<int> createdTime;
  final Value<String> status;
  final Value<String> extend;
  final Value<int> sendTime;
  final Value<int> flag;
  final Value<bool> read;
  final Value<String> rawJson;
  final Value<int> cachedAt;
  final Value<int> rowid;
  const CachedMessagesCompanion({
    this.accountUserId = const Value.absent(),
    this.sessionType = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.messageKey = const Value.absent(),
    this.msgId = const Value.absent(),
    this.token = const Value.absent(),
    this.kind = const Value.absent(),
    this.payloadType = const Value.absent(),
    this.fromId = const Value.absent(),
    this.fromName = const Value.absent(),
    this.toId = const Value.absent(),
    this.content = const Value.absent(),
    this.quote = const Value.absent(),
    this.createdTime = const Value.absent(),
    this.status = const Value.absent(),
    this.extend = const Value.absent(),
    this.sendTime = const Value.absent(),
    this.flag = const Value.absent(),
    this.read = const Value.absent(),
    this.rawJson = const Value.absent(),
    this.cachedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedMessagesCompanion.insert({
    required int accountUserId,
    required String sessionType,
    required int sessionId,
    required String messageKey,
    required int msgId,
    required String token,
    required String kind,
    required String payloadType,
    required int fromId,
    required String fromName,
    required int toId,
    required String content,
    required String quote,
    required int createdTime,
    required String status,
    required String extend,
    required int sendTime,
    required int flag,
    required bool read,
    required String rawJson,
    required int cachedAt,
    this.rowid = const Value.absent(),
  }) : accountUserId = Value(accountUserId),
       sessionType = Value(sessionType),
       sessionId = Value(sessionId),
       messageKey = Value(messageKey),
       msgId = Value(msgId),
       token = Value(token),
       kind = Value(kind),
       payloadType = Value(payloadType),
       fromId = Value(fromId),
       fromName = Value(fromName),
       toId = Value(toId),
       content = Value(content),
       quote = Value(quote),
       createdTime = Value(createdTime),
       status = Value(status),
       extend = Value(extend),
       sendTime = Value(sendTime),
       flag = Value(flag),
       read = Value(read),
       rawJson = Value(rawJson),
       cachedAt = Value(cachedAt);
  static Insertable<CachedMessage> custom({
    Expression<int>? accountUserId,
    Expression<String>? sessionType,
    Expression<int>? sessionId,
    Expression<String>? messageKey,
    Expression<int>? msgId,
    Expression<String>? token,
    Expression<String>? kind,
    Expression<String>? payloadType,
    Expression<int>? fromId,
    Expression<String>? fromName,
    Expression<int>? toId,
    Expression<String>? content,
    Expression<String>? quote,
    Expression<int>? createdTime,
    Expression<String>? status,
    Expression<String>? extend,
    Expression<int>? sendTime,
    Expression<int>? flag,
    Expression<bool>? read,
    Expression<String>? rawJson,
    Expression<int>? cachedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (accountUserId != null) 'account_user_id': accountUserId,
      if (sessionType != null) 'session_type': sessionType,
      if (sessionId != null) 'session_id': sessionId,
      if (messageKey != null) 'message_key': messageKey,
      if (msgId != null) 'msg_id': msgId,
      if (token != null) 'token': token,
      if (kind != null) 'kind': kind,
      if (payloadType != null) 'payload_type': payloadType,
      if (fromId != null) 'from_id': fromId,
      if (fromName != null) 'from_name': fromName,
      if (toId != null) 'to_id': toId,
      if (content != null) 'content': content,
      if (quote != null) 'quote': quote,
      if (createdTime != null) 'created_time': createdTime,
      if (status != null) 'status': status,
      if (extend != null) 'extend': extend,
      if (sendTime != null) 'send_time': sendTime,
      if (flag != null) 'flag': flag,
      if (read != null) 'read': read,
      if (rawJson != null) 'raw_json': rawJson,
      if (cachedAt != null) 'cached_at': cachedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedMessagesCompanion copyWith({
    Value<int>? accountUserId,
    Value<String>? sessionType,
    Value<int>? sessionId,
    Value<String>? messageKey,
    Value<int>? msgId,
    Value<String>? token,
    Value<String>? kind,
    Value<String>? payloadType,
    Value<int>? fromId,
    Value<String>? fromName,
    Value<int>? toId,
    Value<String>? content,
    Value<String>? quote,
    Value<int>? createdTime,
    Value<String>? status,
    Value<String>? extend,
    Value<int>? sendTime,
    Value<int>? flag,
    Value<bool>? read,
    Value<String>? rawJson,
    Value<int>? cachedAt,
    Value<int>? rowid,
  }) {
    return CachedMessagesCompanion(
      accountUserId: accountUserId ?? this.accountUserId,
      sessionType: sessionType ?? this.sessionType,
      sessionId: sessionId ?? this.sessionId,
      messageKey: messageKey ?? this.messageKey,
      msgId: msgId ?? this.msgId,
      token: token ?? this.token,
      kind: kind ?? this.kind,
      payloadType: payloadType ?? this.payloadType,
      fromId: fromId ?? this.fromId,
      fromName: fromName ?? this.fromName,
      toId: toId ?? this.toId,
      content: content ?? this.content,
      quote: quote ?? this.quote,
      createdTime: createdTime ?? this.createdTime,
      status: status ?? this.status,
      extend: extend ?? this.extend,
      sendTime: sendTime ?? this.sendTime,
      flag: flag ?? this.flag,
      read: read ?? this.read,
      rawJson: rawJson ?? this.rawJson,
      cachedAt: cachedAt ?? this.cachedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (accountUserId.present) {
      map['account_user_id'] = Variable<int>(accountUserId.value);
    }
    if (sessionType.present) {
      map['session_type'] = Variable<String>(sessionType.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<int>(sessionId.value);
    }
    if (messageKey.present) {
      map['message_key'] = Variable<String>(messageKey.value);
    }
    if (msgId.present) {
      map['msg_id'] = Variable<int>(msgId.value);
    }
    if (token.present) {
      map['token'] = Variable<String>(token.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (payloadType.present) {
      map['payload_type'] = Variable<String>(payloadType.value);
    }
    if (fromId.present) {
      map['from_id'] = Variable<int>(fromId.value);
    }
    if (fromName.present) {
      map['from_name'] = Variable<String>(fromName.value);
    }
    if (toId.present) {
      map['to_id'] = Variable<int>(toId.value);
    }
    if (content.present) {
      map['content'] = Variable<String>(content.value);
    }
    if (quote.present) {
      map['quote'] = Variable<String>(quote.value);
    }
    if (createdTime.present) {
      map['created_time'] = Variable<int>(createdTime.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (extend.present) {
      map['extend'] = Variable<String>(extend.value);
    }
    if (sendTime.present) {
      map['send_time'] = Variable<int>(sendTime.value);
    }
    if (flag.present) {
      map['flag'] = Variable<int>(flag.value);
    }
    if (read.present) {
      map['read'] = Variable<bool>(read.value);
    }
    if (rawJson.present) {
      map['raw_json'] = Variable<String>(rawJson.value);
    }
    if (cachedAt.present) {
      map['cached_at'] = Variable<int>(cachedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedMessagesCompanion(')
          ..write('accountUserId: $accountUserId, ')
          ..write('sessionType: $sessionType, ')
          ..write('sessionId: $sessionId, ')
          ..write('messageKey: $messageKey, ')
          ..write('msgId: $msgId, ')
          ..write('token: $token, ')
          ..write('kind: $kind, ')
          ..write('payloadType: $payloadType, ')
          ..write('fromId: $fromId, ')
          ..write('fromName: $fromName, ')
          ..write('toId: $toId, ')
          ..write('content: $content, ')
          ..write('quote: $quote, ')
          ..write('createdTime: $createdTime, ')
          ..write('status: $status, ')
          ..write('extend: $extend, ')
          ..write('sendTime: $sendTime, ')
          ..write('flag: $flag, ')
          ..write('read: $read, ')
          ..write('rawJson: $rawJson, ')
          ..write('cachedAt: $cachedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SessionCacheStatesTable extends SessionCacheStates
    with TableInfo<$SessionCacheStatesTable, SessionCacheState> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SessionCacheStatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _accountUserIdMeta = const VerificationMeta(
    'accountUserId',
  );
  @override
  late final GeneratedColumn<int> accountUserId = GeneratedColumn<int>(
    'account_user_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sessionTypeMeta = const VerificationMeta(
    'sessionType',
  );
  @override
  late final GeneratedColumn<String> sessionType = GeneratedColumn<String>(
    'session_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sessionIdMeta = const VerificationMeta(
    'sessionId',
  );
  @override
  late final GeneratedColumn<int> sessionId = GeneratedColumn<int>(
    'session_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _earliestMsgIdMeta = const VerificationMeta(
    'earliestMsgId',
  );
  @override
  late final GeneratedColumn<int> earliestMsgId = GeneratedColumn<int>(
    'earliest_msg_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _latestMsgIdMeta = const VerificationMeta(
    'latestMsgId',
  );
  @override
  late final GeneratedColumn<int> latestMsgId = GeneratedColumn<int>(
    'latest_msg_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _reachedHistoryStartMeta =
      const VerificationMeta('reachedHistoryStart');
  @override
  late final GeneratedColumn<bool> reachedHistoryStart = GeneratedColumn<bool>(
    'reached_history_start',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("reached_history_start" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _lastSyncAtMeta = const VerificationMeta(
    'lastSyncAt',
  );
  @override
  late final GeneratedColumn<int> lastSyncAt = GeneratedColumn<int>(
    'last_sync_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    accountUserId,
    sessionType,
    sessionId,
    earliestMsgId,
    latestMsgId,
    reachedHistoryStart,
    lastSyncAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'session_cache_states';
  @override
  VerificationContext validateIntegrity(
    Insertable<SessionCacheState> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('account_user_id')) {
      context.handle(
        _accountUserIdMeta,
        accountUserId.isAcceptableOrUnknown(
          data['account_user_id']!,
          _accountUserIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_accountUserIdMeta);
    }
    if (data.containsKey('session_type')) {
      context.handle(
        _sessionTypeMeta,
        sessionType.isAcceptableOrUnknown(
          data['session_type']!,
          _sessionTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sessionTypeMeta);
    }
    if (data.containsKey('session_id')) {
      context.handle(
        _sessionIdMeta,
        sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta),
      );
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('earliest_msg_id')) {
      context.handle(
        _earliestMsgIdMeta,
        earliestMsgId.isAcceptableOrUnknown(
          data['earliest_msg_id']!,
          _earliestMsgIdMeta,
        ),
      );
    }
    if (data.containsKey('latest_msg_id')) {
      context.handle(
        _latestMsgIdMeta,
        latestMsgId.isAcceptableOrUnknown(
          data['latest_msg_id']!,
          _latestMsgIdMeta,
        ),
      );
    }
    if (data.containsKey('reached_history_start')) {
      context.handle(
        _reachedHistoryStartMeta,
        reachedHistoryStart.isAcceptableOrUnknown(
          data['reached_history_start']!,
          _reachedHistoryStartMeta,
        ),
      );
    }
    if (data.containsKey('last_sync_at')) {
      context.handle(
        _lastSyncAtMeta,
        lastSyncAt.isAcceptableOrUnknown(
          data['last_sync_at']!,
          _lastSyncAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {
    accountUserId,
    sessionType,
    sessionId,
  };
  @override
  SessionCacheState map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SessionCacheState(
      accountUserId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}account_user_id'],
      )!,
      sessionType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}session_type'],
      )!,
      sessionId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}session_id'],
      )!,
      earliestMsgId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}earliest_msg_id'],
      )!,
      latestMsgId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}latest_msg_id'],
      )!,
      reachedHistoryStart: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}reached_history_start'],
      )!,
      lastSyncAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}last_sync_at'],
      )!,
    );
  }

  @override
  $SessionCacheStatesTable createAlias(String alias) {
    return $SessionCacheStatesTable(attachedDatabase, alias);
  }
}

class SessionCacheState extends DataClass
    implements Insertable<SessionCacheState> {
  final int accountUserId;
  final String sessionType;
  final int sessionId;
  final int earliestMsgId;
  final int latestMsgId;
  final bool reachedHistoryStart;
  final int lastSyncAt;
  const SessionCacheState({
    required this.accountUserId,
    required this.sessionType,
    required this.sessionId,
    required this.earliestMsgId,
    required this.latestMsgId,
    required this.reachedHistoryStart,
    required this.lastSyncAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['account_user_id'] = Variable<int>(accountUserId);
    map['session_type'] = Variable<String>(sessionType);
    map['session_id'] = Variable<int>(sessionId);
    map['earliest_msg_id'] = Variable<int>(earliestMsgId);
    map['latest_msg_id'] = Variable<int>(latestMsgId);
    map['reached_history_start'] = Variable<bool>(reachedHistoryStart);
    map['last_sync_at'] = Variable<int>(lastSyncAt);
    return map;
  }

  SessionCacheStatesCompanion toCompanion(bool nullToAbsent) {
    return SessionCacheStatesCompanion(
      accountUserId: Value(accountUserId),
      sessionType: Value(sessionType),
      sessionId: Value(sessionId),
      earliestMsgId: Value(earliestMsgId),
      latestMsgId: Value(latestMsgId),
      reachedHistoryStart: Value(reachedHistoryStart),
      lastSyncAt: Value(lastSyncAt),
    );
  }

  factory SessionCacheState.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SessionCacheState(
      accountUserId: serializer.fromJson<int>(json['accountUserId']),
      sessionType: serializer.fromJson<String>(json['sessionType']),
      sessionId: serializer.fromJson<int>(json['sessionId']),
      earliestMsgId: serializer.fromJson<int>(json['earliestMsgId']),
      latestMsgId: serializer.fromJson<int>(json['latestMsgId']),
      reachedHistoryStart: serializer.fromJson<bool>(
        json['reachedHistoryStart'],
      ),
      lastSyncAt: serializer.fromJson<int>(json['lastSyncAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'accountUserId': serializer.toJson<int>(accountUserId),
      'sessionType': serializer.toJson<String>(sessionType),
      'sessionId': serializer.toJson<int>(sessionId),
      'earliestMsgId': serializer.toJson<int>(earliestMsgId),
      'latestMsgId': serializer.toJson<int>(latestMsgId),
      'reachedHistoryStart': serializer.toJson<bool>(reachedHistoryStart),
      'lastSyncAt': serializer.toJson<int>(lastSyncAt),
    };
  }

  SessionCacheState copyWith({
    int? accountUserId,
    String? sessionType,
    int? sessionId,
    int? earliestMsgId,
    int? latestMsgId,
    bool? reachedHistoryStart,
    int? lastSyncAt,
  }) => SessionCacheState(
    accountUserId: accountUserId ?? this.accountUserId,
    sessionType: sessionType ?? this.sessionType,
    sessionId: sessionId ?? this.sessionId,
    earliestMsgId: earliestMsgId ?? this.earliestMsgId,
    latestMsgId: latestMsgId ?? this.latestMsgId,
    reachedHistoryStart: reachedHistoryStart ?? this.reachedHistoryStart,
    lastSyncAt: lastSyncAt ?? this.lastSyncAt,
  );
  SessionCacheState copyWithCompanion(SessionCacheStatesCompanion data) {
    return SessionCacheState(
      accountUserId: data.accountUserId.present
          ? data.accountUserId.value
          : this.accountUserId,
      sessionType: data.sessionType.present
          ? data.sessionType.value
          : this.sessionType,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      earliestMsgId: data.earliestMsgId.present
          ? data.earliestMsgId.value
          : this.earliestMsgId,
      latestMsgId: data.latestMsgId.present
          ? data.latestMsgId.value
          : this.latestMsgId,
      reachedHistoryStart: data.reachedHistoryStart.present
          ? data.reachedHistoryStart.value
          : this.reachedHistoryStart,
      lastSyncAt: data.lastSyncAt.present
          ? data.lastSyncAt.value
          : this.lastSyncAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SessionCacheState(')
          ..write('accountUserId: $accountUserId, ')
          ..write('sessionType: $sessionType, ')
          ..write('sessionId: $sessionId, ')
          ..write('earliestMsgId: $earliestMsgId, ')
          ..write('latestMsgId: $latestMsgId, ')
          ..write('reachedHistoryStart: $reachedHistoryStart, ')
          ..write('lastSyncAt: $lastSyncAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    accountUserId,
    sessionType,
    sessionId,
    earliestMsgId,
    latestMsgId,
    reachedHistoryStart,
    lastSyncAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SessionCacheState &&
          other.accountUserId == this.accountUserId &&
          other.sessionType == this.sessionType &&
          other.sessionId == this.sessionId &&
          other.earliestMsgId == this.earliestMsgId &&
          other.latestMsgId == this.latestMsgId &&
          other.reachedHistoryStart == this.reachedHistoryStart &&
          other.lastSyncAt == this.lastSyncAt);
}

class SessionCacheStatesCompanion extends UpdateCompanion<SessionCacheState> {
  final Value<int> accountUserId;
  final Value<String> sessionType;
  final Value<int> sessionId;
  final Value<int> earliestMsgId;
  final Value<int> latestMsgId;
  final Value<bool> reachedHistoryStart;
  final Value<int> lastSyncAt;
  final Value<int> rowid;
  const SessionCacheStatesCompanion({
    this.accountUserId = const Value.absent(),
    this.sessionType = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.earliestMsgId = const Value.absent(),
    this.latestMsgId = const Value.absent(),
    this.reachedHistoryStart = const Value.absent(),
    this.lastSyncAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  SessionCacheStatesCompanion.insert({
    required int accountUserId,
    required String sessionType,
    required int sessionId,
    this.earliestMsgId = const Value.absent(),
    this.latestMsgId = const Value.absent(),
    this.reachedHistoryStart = const Value.absent(),
    this.lastSyncAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : accountUserId = Value(accountUserId),
       sessionType = Value(sessionType),
       sessionId = Value(sessionId);
  static Insertable<SessionCacheState> custom({
    Expression<int>? accountUserId,
    Expression<String>? sessionType,
    Expression<int>? sessionId,
    Expression<int>? earliestMsgId,
    Expression<int>? latestMsgId,
    Expression<bool>? reachedHistoryStart,
    Expression<int>? lastSyncAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (accountUserId != null) 'account_user_id': accountUserId,
      if (sessionType != null) 'session_type': sessionType,
      if (sessionId != null) 'session_id': sessionId,
      if (earliestMsgId != null) 'earliest_msg_id': earliestMsgId,
      if (latestMsgId != null) 'latest_msg_id': latestMsgId,
      if (reachedHistoryStart != null)
        'reached_history_start': reachedHistoryStart,
      if (lastSyncAt != null) 'last_sync_at': lastSyncAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  SessionCacheStatesCompanion copyWith({
    Value<int>? accountUserId,
    Value<String>? sessionType,
    Value<int>? sessionId,
    Value<int>? earliestMsgId,
    Value<int>? latestMsgId,
    Value<bool>? reachedHistoryStart,
    Value<int>? lastSyncAt,
    Value<int>? rowid,
  }) {
    return SessionCacheStatesCompanion(
      accountUserId: accountUserId ?? this.accountUserId,
      sessionType: sessionType ?? this.sessionType,
      sessionId: sessionId ?? this.sessionId,
      earliestMsgId: earliestMsgId ?? this.earliestMsgId,
      latestMsgId: latestMsgId ?? this.latestMsgId,
      reachedHistoryStart: reachedHistoryStart ?? this.reachedHistoryStart,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (accountUserId.present) {
      map['account_user_id'] = Variable<int>(accountUserId.value);
    }
    if (sessionType.present) {
      map['session_type'] = Variable<String>(sessionType.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<int>(sessionId.value);
    }
    if (earliestMsgId.present) {
      map['earliest_msg_id'] = Variable<int>(earliestMsgId.value);
    }
    if (latestMsgId.present) {
      map['latest_msg_id'] = Variable<int>(latestMsgId.value);
    }
    if (reachedHistoryStart.present) {
      map['reached_history_start'] = Variable<bool>(reachedHistoryStart.value);
    }
    if (lastSyncAt.present) {
      map['last_sync_at'] = Variable<int>(lastSyncAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SessionCacheStatesCompanion(')
          ..write('accountUserId: $accountUserId, ')
          ..write('sessionType: $sessionType, ')
          ..write('sessionId: $sessionId, ')
          ..write('earliestMsgId: $earliestMsgId, ')
          ..write('latestMsgId: $latestMsgId, ')
          ..write('reachedHistoryStart: $reachedHistoryStart, ')
          ..write('lastSyncAt: $lastSyncAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $HomeBootstrapCachesTable extends HomeBootstrapCaches
    with TableInfo<$HomeBootstrapCachesTable, HomeBootstrapCache> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HomeBootstrapCachesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _accountUserIdMeta = const VerificationMeta(
    'accountUserId',
  );
  @override
  late final GeneratedColumn<int> accountUserId = GeneratedColumn<int>(
    'account_user_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _snapshotJsonMeta = const VerificationMeta(
    'snapshotJson',
  );
  @override
  late final GeneratedColumn<String> snapshotJson = GeneratedColumn<String>(
    'snapshot_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cachedAtMeta = const VerificationMeta(
    'cachedAt',
  );
  @override
  late final GeneratedColumn<int> cachedAt = GeneratedColumn<int>(
    'cached_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [accountUserId, snapshotJson, cachedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'home_bootstrap_caches';
  @override
  VerificationContext validateIntegrity(
    Insertable<HomeBootstrapCache> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('account_user_id')) {
      context.handle(
        _accountUserIdMeta,
        accountUserId.isAcceptableOrUnknown(
          data['account_user_id']!,
          _accountUserIdMeta,
        ),
      );
    }
    if (data.containsKey('snapshot_json')) {
      context.handle(
        _snapshotJsonMeta,
        snapshotJson.isAcceptableOrUnknown(
          data['snapshot_json']!,
          _snapshotJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_snapshotJsonMeta);
    }
    if (data.containsKey('cached_at')) {
      context.handle(
        _cachedAtMeta,
        cachedAt.isAcceptableOrUnknown(data['cached_at']!, _cachedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_cachedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {accountUserId};
  @override
  HomeBootstrapCache map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HomeBootstrapCache(
      accountUserId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}account_user_id'],
      )!,
      snapshotJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}snapshot_json'],
      )!,
      cachedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cached_at'],
      )!,
    );
  }

  @override
  $HomeBootstrapCachesTable createAlias(String alias) {
    return $HomeBootstrapCachesTable(attachedDatabase, alias);
  }
}

class HomeBootstrapCache extends DataClass
    implements Insertable<HomeBootstrapCache> {
  final int accountUserId;
  final String snapshotJson;
  final int cachedAt;
  const HomeBootstrapCache({
    required this.accountUserId,
    required this.snapshotJson,
    required this.cachedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['account_user_id'] = Variable<int>(accountUserId);
    map['snapshot_json'] = Variable<String>(snapshotJson);
    map['cached_at'] = Variable<int>(cachedAt);
    return map;
  }

  HomeBootstrapCachesCompanion toCompanion(bool nullToAbsent) {
    return HomeBootstrapCachesCompanion(
      accountUserId: Value(accountUserId),
      snapshotJson: Value(snapshotJson),
      cachedAt: Value(cachedAt),
    );
  }

  factory HomeBootstrapCache.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HomeBootstrapCache(
      accountUserId: serializer.fromJson<int>(json['accountUserId']),
      snapshotJson: serializer.fromJson<String>(json['snapshotJson']),
      cachedAt: serializer.fromJson<int>(json['cachedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'accountUserId': serializer.toJson<int>(accountUserId),
      'snapshotJson': serializer.toJson<String>(snapshotJson),
      'cachedAt': serializer.toJson<int>(cachedAt),
    };
  }

  HomeBootstrapCache copyWith({
    int? accountUserId,
    String? snapshotJson,
    int? cachedAt,
  }) => HomeBootstrapCache(
    accountUserId: accountUserId ?? this.accountUserId,
    snapshotJson: snapshotJson ?? this.snapshotJson,
    cachedAt: cachedAt ?? this.cachedAt,
  );
  HomeBootstrapCache copyWithCompanion(HomeBootstrapCachesCompanion data) {
    return HomeBootstrapCache(
      accountUserId: data.accountUserId.present
          ? data.accountUserId.value
          : this.accountUserId,
      snapshotJson: data.snapshotJson.present
          ? data.snapshotJson.value
          : this.snapshotJson,
      cachedAt: data.cachedAt.present ? data.cachedAt.value : this.cachedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HomeBootstrapCache(')
          ..write('accountUserId: $accountUserId, ')
          ..write('snapshotJson: $snapshotJson, ')
          ..write('cachedAt: $cachedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(accountUserId, snapshotJson, cachedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HomeBootstrapCache &&
          other.accountUserId == this.accountUserId &&
          other.snapshotJson == this.snapshotJson &&
          other.cachedAt == this.cachedAt);
}

class HomeBootstrapCachesCompanion extends UpdateCompanion<HomeBootstrapCache> {
  final Value<int> accountUserId;
  final Value<String> snapshotJson;
  final Value<int> cachedAt;
  const HomeBootstrapCachesCompanion({
    this.accountUserId = const Value.absent(),
    this.snapshotJson = const Value.absent(),
    this.cachedAt = const Value.absent(),
  });
  HomeBootstrapCachesCompanion.insert({
    this.accountUserId = const Value.absent(),
    required String snapshotJson,
    required int cachedAt,
  }) : snapshotJson = Value(snapshotJson),
       cachedAt = Value(cachedAt);
  static Insertable<HomeBootstrapCache> custom({
    Expression<int>? accountUserId,
    Expression<String>? snapshotJson,
    Expression<int>? cachedAt,
  }) {
    return RawValuesInsertable({
      if (accountUserId != null) 'account_user_id': accountUserId,
      if (snapshotJson != null) 'snapshot_json': snapshotJson,
      if (cachedAt != null) 'cached_at': cachedAt,
    });
  }

  HomeBootstrapCachesCompanion copyWith({
    Value<int>? accountUserId,
    Value<String>? snapshotJson,
    Value<int>? cachedAt,
  }) {
    return HomeBootstrapCachesCompanion(
      accountUserId: accountUserId ?? this.accountUserId,
      snapshotJson: snapshotJson ?? this.snapshotJson,
      cachedAt: cachedAt ?? this.cachedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (accountUserId.present) {
      map['account_user_id'] = Variable<int>(accountUserId.value);
    }
    if (snapshotJson.present) {
      map['snapshot_json'] = Variable<String>(snapshotJson.value);
    }
    if (cachedAt.present) {
      map['cached_at'] = Variable<int>(cachedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HomeBootstrapCachesCompanion(')
          ..write('accountUserId: $accountUserId, ')
          ..write('snapshotJson: $snapshotJson, ')
          ..write('cachedAt: $cachedAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $CachedMessagesTable cachedMessages = $CachedMessagesTable(this);
  late final $SessionCacheStatesTable sessionCacheStates =
      $SessionCacheStatesTable(this);
  late final $HomeBootstrapCachesTable homeBootstrapCaches =
      $HomeBootstrapCachesTable(this);
  late final Index cachedMessagesSessionCreatedTime = Index(
    'cached_messages_session_created_time',
    'CREATE INDEX cached_messages_session_created_time ON cached_messages (account_user_id, session_type, session_id, created_time ASC)',
  );
  late final Index cachedMessagesSessionMsgId = Index(
    'cached_messages_session_msg_id',
    'CREATE INDEX cached_messages_session_msg_id ON cached_messages (account_user_id, session_type, session_id, msg_id ASC)',
  );
  late final Index cachedMessagesSessionPayloadCreatedTime = Index(
    'cached_messages_session_payload_created_time',
    'CREATE INDEX cached_messages_session_payload_created_time ON cached_messages (account_user_id, session_type, session_id, payload_type, created_time ASC)',
  );
  late final Index sessionCacheStatesAccount = Index(
    'session_cache_states_account',
    'CREATE INDEX session_cache_states_account ON session_cache_states (account_user_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    cachedMessages,
    sessionCacheStates,
    homeBootstrapCaches,
    cachedMessagesSessionCreatedTime,
    cachedMessagesSessionMsgId,
    cachedMessagesSessionPayloadCreatedTime,
    sessionCacheStatesAccount,
  ];
}

typedef $$CachedMessagesTableCreateCompanionBuilder =
    CachedMessagesCompanion Function({
      required int accountUserId,
      required String sessionType,
      required int sessionId,
      required String messageKey,
      required int msgId,
      required String token,
      required String kind,
      required String payloadType,
      required int fromId,
      required String fromName,
      required int toId,
      required String content,
      required String quote,
      required int createdTime,
      required String status,
      required String extend,
      required int sendTime,
      required int flag,
      required bool read,
      required String rawJson,
      required int cachedAt,
      Value<int> rowid,
    });
typedef $$CachedMessagesTableUpdateCompanionBuilder =
    CachedMessagesCompanion Function({
      Value<int> accountUserId,
      Value<String> sessionType,
      Value<int> sessionId,
      Value<String> messageKey,
      Value<int> msgId,
      Value<String> token,
      Value<String> kind,
      Value<String> payloadType,
      Value<int> fromId,
      Value<String> fromName,
      Value<int> toId,
      Value<String> content,
      Value<String> quote,
      Value<int> createdTime,
      Value<String> status,
      Value<String> extend,
      Value<int> sendTime,
      Value<int> flag,
      Value<bool> read,
      Value<String> rawJson,
      Value<int> cachedAt,
      Value<int> rowid,
    });

class $$CachedMessagesTableFilterComposer
    extends Composer<_$AppDatabase, $CachedMessagesTable> {
  $$CachedMessagesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get accountUserId => $composableBuilder(
    column: $table.accountUserId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sessionType => $composableBuilder(
    column: $table.sessionType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get messageKey => $composableBuilder(
    column: $table.messageKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get msgId => $composableBuilder(
    column: $table.msgId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get token => $composableBuilder(
    column: $table.token,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadType => $composableBuilder(
    column: $table.payloadType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fromId => $composableBuilder(
    column: $table.fromId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fromName => $composableBuilder(
    column: $table.fromName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get toId => $composableBuilder(
    column: $table.toId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get quote => $composableBuilder(
    column: $table.quote,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdTime => $composableBuilder(
    column: $table.createdTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extend => $composableBuilder(
    column: $table.extend,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sendTime => $composableBuilder(
    column: $table.sendTime,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get flag => $composableBuilder(
    column: $table.flag,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get read => $composableBuilder(
    column: $table.read,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get rawJson => $composableBuilder(
    column: $table.rawJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get cachedAt => $composableBuilder(
    column: $table.cachedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CachedMessagesTableOrderingComposer
    extends Composer<_$AppDatabase, $CachedMessagesTable> {
  $$CachedMessagesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get accountUserId => $composableBuilder(
    column: $table.accountUserId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sessionType => $composableBuilder(
    column: $table.sessionType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get messageKey => $composableBuilder(
    column: $table.messageKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get msgId => $composableBuilder(
    column: $table.msgId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get token => $composableBuilder(
    column: $table.token,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadType => $composableBuilder(
    column: $table.payloadType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fromId => $composableBuilder(
    column: $table.fromId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fromName => $composableBuilder(
    column: $table.fromName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get toId => $composableBuilder(
    column: $table.toId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get content => $composableBuilder(
    column: $table.content,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get quote => $composableBuilder(
    column: $table.quote,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdTime => $composableBuilder(
    column: $table.createdTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extend => $composableBuilder(
    column: $table.extend,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sendTime => $composableBuilder(
    column: $table.sendTime,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get flag => $composableBuilder(
    column: $table.flag,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get read => $composableBuilder(
    column: $table.read,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get rawJson => $composableBuilder(
    column: $table.rawJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get cachedAt => $composableBuilder(
    column: $table.cachedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CachedMessagesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CachedMessagesTable> {
  $$CachedMessagesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get accountUserId => $composableBuilder(
    column: $table.accountUserId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sessionType => $composableBuilder(
    column: $table.sessionType,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<String> get messageKey => $composableBuilder(
    column: $table.messageKey,
    builder: (column) => column,
  );

  GeneratedColumn<int> get msgId =>
      $composableBuilder(column: $table.msgId, builder: (column) => column);

  GeneratedColumn<String> get token =>
      $composableBuilder(column: $table.token, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get payloadType => $composableBuilder(
    column: $table.payloadType,
    builder: (column) => column,
  );

  GeneratedColumn<int> get fromId =>
      $composableBuilder(column: $table.fromId, builder: (column) => column);

  GeneratedColumn<String> get fromName =>
      $composableBuilder(column: $table.fromName, builder: (column) => column);

  GeneratedColumn<int> get toId =>
      $composableBuilder(column: $table.toId, builder: (column) => column);

  GeneratedColumn<String> get content =>
      $composableBuilder(column: $table.content, builder: (column) => column);

  GeneratedColumn<String> get quote =>
      $composableBuilder(column: $table.quote, builder: (column) => column);

  GeneratedColumn<int> get createdTime => $composableBuilder(
    column: $table.createdTime,
    builder: (column) => column,
  );

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get extend =>
      $composableBuilder(column: $table.extend, builder: (column) => column);

  GeneratedColumn<int> get sendTime =>
      $composableBuilder(column: $table.sendTime, builder: (column) => column);

  GeneratedColumn<int> get flag =>
      $composableBuilder(column: $table.flag, builder: (column) => column);

  GeneratedColumn<bool> get read =>
      $composableBuilder(column: $table.read, builder: (column) => column);

  GeneratedColumn<String> get rawJson =>
      $composableBuilder(column: $table.rawJson, builder: (column) => column);

  GeneratedColumn<int> get cachedAt =>
      $composableBuilder(column: $table.cachedAt, builder: (column) => column);
}

class $$CachedMessagesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $CachedMessagesTable,
          CachedMessage,
          $$CachedMessagesTableFilterComposer,
          $$CachedMessagesTableOrderingComposer,
          $$CachedMessagesTableAnnotationComposer,
          $$CachedMessagesTableCreateCompanionBuilder,
          $$CachedMessagesTableUpdateCompanionBuilder,
          (
            CachedMessage,
            BaseReferences<_$AppDatabase, $CachedMessagesTable, CachedMessage>,
          ),
          CachedMessage,
          PrefetchHooks Function()
        > {
  $$CachedMessagesTableTableManager(
    _$AppDatabase db,
    $CachedMessagesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedMessagesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedMessagesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedMessagesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> accountUserId = const Value.absent(),
                Value<String> sessionType = const Value.absent(),
                Value<int> sessionId = const Value.absent(),
                Value<String> messageKey = const Value.absent(),
                Value<int> msgId = const Value.absent(),
                Value<String> token = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> payloadType = const Value.absent(),
                Value<int> fromId = const Value.absent(),
                Value<String> fromName = const Value.absent(),
                Value<int> toId = const Value.absent(),
                Value<String> content = const Value.absent(),
                Value<String> quote = const Value.absent(),
                Value<int> createdTime = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<String> extend = const Value.absent(),
                Value<int> sendTime = const Value.absent(),
                Value<int> flag = const Value.absent(),
                Value<bool> read = const Value.absent(),
                Value<String> rawJson = const Value.absent(),
                Value<int> cachedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CachedMessagesCompanion(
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
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int accountUserId,
                required String sessionType,
                required int sessionId,
                required String messageKey,
                required int msgId,
                required String token,
                required String kind,
                required String payloadType,
                required int fromId,
                required String fromName,
                required int toId,
                required String content,
                required String quote,
                required int createdTime,
                required String status,
                required String extend,
                required int sendTime,
                required int flag,
                required bool read,
                required String rawJson,
                required int cachedAt,
                Value<int> rowid = const Value.absent(),
              }) => CachedMessagesCompanion.insert(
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
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CachedMessagesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $CachedMessagesTable,
      CachedMessage,
      $$CachedMessagesTableFilterComposer,
      $$CachedMessagesTableOrderingComposer,
      $$CachedMessagesTableAnnotationComposer,
      $$CachedMessagesTableCreateCompanionBuilder,
      $$CachedMessagesTableUpdateCompanionBuilder,
      (
        CachedMessage,
        BaseReferences<_$AppDatabase, $CachedMessagesTable, CachedMessage>,
      ),
      CachedMessage,
      PrefetchHooks Function()
    >;
typedef $$SessionCacheStatesTableCreateCompanionBuilder =
    SessionCacheStatesCompanion Function({
      required int accountUserId,
      required String sessionType,
      required int sessionId,
      Value<int> earliestMsgId,
      Value<int> latestMsgId,
      Value<bool> reachedHistoryStart,
      Value<int> lastSyncAt,
      Value<int> rowid,
    });
typedef $$SessionCacheStatesTableUpdateCompanionBuilder =
    SessionCacheStatesCompanion Function({
      Value<int> accountUserId,
      Value<String> sessionType,
      Value<int> sessionId,
      Value<int> earliestMsgId,
      Value<int> latestMsgId,
      Value<bool> reachedHistoryStart,
      Value<int> lastSyncAt,
      Value<int> rowid,
    });

class $$SessionCacheStatesTableFilterComposer
    extends Composer<_$AppDatabase, $SessionCacheStatesTable> {
  $$SessionCacheStatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get accountUserId => $composableBuilder(
    column: $table.accountUserId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sessionType => $composableBuilder(
    column: $table.sessionType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get earliestMsgId => $composableBuilder(
    column: $table.earliestMsgId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get latestMsgId => $composableBuilder(
    column: $table.latestMsgId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get reachedHistoryStart => $composableBuilder(
    column: $table.reachedHistoryStart,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get lastSyncAt => $composableBuilder(
    column: $table.lastSyncAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$SessionCacheStatesTableOrderingComposer
    extends Composer<_$AppDatabase, $SessionCacheStatesTable> {
  $$SessionCacheStatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get accountUserId => $composableBuilder(
    column: $table.accountUserId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sessionType => $composableBuilder(
    column: $table.sessionType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sessionId => $composableBuilder(
    column: $table.sessionId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get earliestMsgId => $composableBuilder(
    column: $table.earliestMsgId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get latestMsgId => $composableBuilder(
    column: $table.latestMsgId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get reachedHistoryStart => $composableBuilder(
    column: $table.reachedHistoryStart,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get lastSyncAt => $composableBuilder(
    column: $table.lastSyncAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$SessionCacheStatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $SessionCacheStatesTable> {
  $$SessionCacheStatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get accountUserId => $composableBuilder(
    column: $table.accountUserId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sessionType => $composableBuilder(
    column: $table.sessionType,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<int> get earliestMsgId => $composableBuilder(
    column: $table.earliestMsgId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get latestMsgId => $composableBuilder(
    column: $table.latestMsgId,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get reachedHistoryStart => $composableBuilder(
    column: $table.reachedHistoryStart,
    builder: (column) => column,
  );

  GeneratedColumn<int> get lastSyncAt => $composableBuilder(
    column: $table.lastSyncAt,
    builder: (column) => column,
  );
}

class $$SessionCacheStatesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $SessionCacheStatesTable,
          SessionCacheState,
          $$SessionCacheStatesTableFilterComposer,
          $$SessionCacheStatesTableOrderingComposer,
          $$SessionCacheStatesTableAnnotationComposer,
          $$SessionCacheStatesTableCreateCompanionBuilder,
          $$SessionCacheStatesTableUpdateCompanionBuilder,
          (
            SessionCacheState,
            BaseReferences<
              _$AppDatabase,
              $SessionCacheStatesTable,
              SessionCacheState
            >,
          ),
          SessionCacheState,
          PrefetchHooks Function()
        > {
  $$SessionCacheStatesTableTableManager(
    _$AppDatabase db,
    $SessionCacheStatesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SessionCacheStatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SessionCacheStatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SessionCacheStatesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> accountUserId = const Value.absent(),
                Value<String> sessionType = const Value.absent(),
                Value<int> sessionId = const Value.absent(),
                Value<int> earliestMsgId = const Value.absent(),
                Value<int> latestMsgId = const Value.absent(),
                Value<bool> reachedHistoryStart = const Value.absent(),
                Value<int> lastSyncAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SessionCacheStatesCompanion(
                accountUserId: accountUserId,
                sessionType: sessionType,
                sessionId: sessionId,
                earliestMsgId: earliestMsgId,
                latestMsgId: latestMsgId,
                reachedHistoryStart: reachedHistoryStart,
                lastSyncAt: lastSyncAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int accountUserId,
                required String sessionType,
                required int sessionId,
                Value<int> earliestMsgId = const Value.absent(),
                Value<int> latestMsgId = const Value.absent(),
                Value<bool> reachedHistoryStart = const Value.absent(),
                Value<int> lastSyncAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => SessionCacheStatesCompanion.insert(
                accountUserId: accountUserId,
                sessionType: sessionType,
                sessionId: sessionId,
                earliestMsgId: earliestMsgId,
                latestMsgId: latestMsgId,
                reachedHistoryStart: reachedHistoryStart,
                lastSyncAt: lastSyncAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$SessionCacheStatesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $SessionCacheStatesTable,
      SessionCacheState,
      $$SessionCacheStatesTableFilterComposer,
      $$SessionCacheStatesTableOrderingComposer,
      $$SessionCacheStatesTableAnnotationComposer,
      $$SessionCacheStatesTableCreateCompanionBuilder,
      $$SessionCacheStatesTableUpdateCompanionBuilder,
      (
        SessionCacheState,
        BaseReferences<
          _$AppDatabase,
          $SessionCacheStatesTable,
          SessionCacheState
        >,
      ),
      SessionCacheState,
      PrefetchHooks Function()
    >;
typedef $$HomeBootstrapCachesTableCreateCompanionBuilder =
    HomeBootstrapCachesCompanion Function({
      Value<int> accountUserId,
      required String snapshotJson,
      required int cachedAt,
    });
typedef $$HomeBootstrapCachesTableUpdateCompanionBuilder =
    HomeBootstrapCachesCompanion Function({
      Value<int> accountUserId,
      Value<String> snapshotJson,
      Value<int> cachedAt,
    });

class $$HomeBootstrapCachesTableFilterComposer
    extends Composer<_$AppDatabase, $HomeBootstrapCachesTable> {
  $$HomeBootstrapCachesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get accountUserId => $composableBuilder(
    column: $table.accountUserId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get snapshotJson => $composableBuilder(
    column: $table.snapshotJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get cachedAt => $composableBuilder(
    column: $table.cachedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$HomeBootstrapCachesTableOrderingComposer
    extends Composer<_$AppDatabase, $HomeBootstrapCachesTable> {
  $$HomeBootstrapCachesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get accountUserId => $composableBuilder(
    column: $table.accountUserId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get snapshotJson => $composableBuilder(
    column: $table.snapshotJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get cachedAt => $composableBuilder(
    column: $table.cachedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$HomeBootstrapCachesTableAnnotationComposer
    extends Composer<_$AppDatabase, $HomeBootstrapCachesTable> {
  $$HomeBootstrapCachesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get accountUserId => $composableBuilder(
    column: $table.accountUserId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get snapshotJson => $composableBuilder(
    column: $table.snapshotJson,
    builder: (column) => column,
  );

  GeneratedColumn<int> get cachedAt =>
      $composableBuilder(column: $table.cachedAt, builder: (column) => column);
}

class $$HomeBootstrapCachesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HomeBootstrapCachesTable,
          HomeBootstrapCache,
          $$HomeBootstrapCachesTableFilterComposer,
          $$HomeBootstrapCachesTableOrderingComposer,
          $$HomeBootstrapCachesTableAnnotationComposer,
          $$HomeBootstrapCachesTableCreateCompanionBuilder,
          $$HomeBootstrapCachesTableUpdateCompanionBuilder,
          (
            HomeBootstrapCache,
            BaseReferences<
              _$AppDatabase,
              $HomeBootstrapCachesTable,
              HomeBootstrapCache
            >,
          ),
          HomeBootstrapCache,
          PrefetchHooks Function()
        > {
  $$HomeBootstrapCachesTableTableManager(
    _$AppDatabase db,
    $HomeBootstrapCachesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HomeBootstrapCachesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HomeBootstrapCachesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$HomeBootstrapCachesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> accountUserId = const Value.absent(),
                Value<String> snapshotJson = const Value.absent(),
                Value<int> cachedAt = const Value.absent(),
              }) => HomeBootstrapCachesCompanion(
                accountUserId: accountUserId,
                snapshotJson: snapshotJson,
                cachedAt: cachedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> accountUserId = const Value.absent(),
                required String snapshotJson,
                required int cachedAt,
              }) => HomeBootstrapCachesCompanion.insert(
                accountUserId: accountUserId,
                snapshotJson: snapshotJson,
                cachedAt: cachedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$HomeBootstrapCachesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HomeBootstrapCachesTable,
      HomeBootstrapCache,
      $$HomeBootstrapCachesTableFilterComposer,
      $$HomeBootstrapCachesTableOrderingComposer,
      $$HomeBootstrapCachesTableAnnotationComposer,
      $$HomeBootstrapCachesTableCreateCompanionBuilder,
      $$HomeBootstrapCachesTableUpdateCompanionBuilder,
      (
        HomeBootstrapCache,
        BaseReferences<
          _$AppDatabase,
          $HomeBootstrapCachesTable,
          HomeBootstrapCache
        >,
      ),
      HomeBootstrapCache,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$CachedMessagesTableTableManager get cachedMessages =>
      $$CachedMessagesTableTableManager(_db, _db.cachedMessages);
  $$SessionCacheStatesTableTableManager get sessionCacheStates =>
      $$SessionCacheStatesTableTableManager(_db, _db.sessionCacheStates);
  $$HomeBootstrapCachesTableTableManager get homeBootstrapCaches =>
      $$HomeBootstrapCachesTableTableManager(_db, _db.homeBootstrapCaches);
}
