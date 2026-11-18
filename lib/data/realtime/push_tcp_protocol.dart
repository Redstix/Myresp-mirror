import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

class PushProtocolException implements Exception {
  const PushProtocolException(this.message);

  final String message;

  @override
  String toString() => message;
}

class PushPacket {
  const PushPacket({
    required this.version,
    required this.command,
    required this.body,
  });

  final int version;
  final int command;
  final Uint8List body;
}

class PushMessageEntry {
  const PushMessageEntry({required this.msgId, required this.content});

  final int msgId;
  final String content;
}

class PushAuthorizationFeedback {
  const PushAuthorizationFeedback({
    required this.clientId,
    required this.token,
    required this.code,
  });

  final String clientId;
  final String token;
  final int code;

  bool get success =>
      code == PushTcpProtocol.codeAuthSuccess ||
      code == PushTcpProtocol.codeAuthSuccessUpdateClientId;
}

class PushErrorFeedback {
  const PushErrorFeedback({required this.code, required this.message});

  final int code;
  final String message;
}

class PushEcho {
  const PushEcho({required this.ack, required this.message});

  final int ack;
  final String message;

  bool get isAsk => ack.isEven;
}

class PushTcpProtocol {
  const PushTcpProtocol._();

  static const magic = 9;
  static const version = 3;
  static const maxPacketLength = 10 * 1024 * 1024;

  static const cmdHeartbeat = 0x01;
  static const cmdAuthorization = 0x02;
  static const cmdMessage = 0x03;
  static const cmdMessageFeedback = 0x83;
  static const cmdAuthorizationFeedback = 0x82;
  static const cmdErrorFeedback = 0x8b;
  static const cmdEcho = 0x32;
  static const codeAuthSuccess = 100;
  static const codeAuthSuccessUpdateClientId = 101;

  static Uint8List buildAuthorization({
    required String accessKey,
    required String securityKey,
    required String deviceId,
    required int userId,
    String clientId = '',
    String token = '',
    String tags = '',
  }) {
    final payload = BytesBuilder(copy: false)
      ..add(_string(accessKey))
      ..add(_string(deviceId))
      ..add(_string(clientId))
      ..add(_string(computeSignature(securityKey, deviceId)))
      ..add(_string(token))
      ..add(_string(userId.toString()))
      ..add(_string(tags));
    return encodePacket(cmdAuthorization, payload.toBytes(), version: version);
  }

  static Uint8List buildHeartbeat({bool screenOn = true}) {
    return encodePacket(
      cmdHeartbeat,
      Uint8List.fromList([screenOn ? 1 : 0]),
      version: version,
    );
  }

  static Uint8List buildMessageFeedback(Iterable<int> msgIds) {
    final ids = msgIds.toList(growable: false);
    if (ids.length > 0xffff) {
      throw const PushProtocolException('消息回执数量过多');
    }
    final writer = _ByteWriter()..writeUint16(ids.length);
    for (final id in ids) {
      writer
        ..writeInt64(id)
        ..writeUint8(1);
    }
    return encodePacket(cmdMessageFeedback, writer.takeBytes());
  }

  static Uint8List buildEchoResponse(PushEcho echo, {required int version}) {
    final payload = BytesBuilder(copy: false)
      ..addByte((echo.ack + 1) & 0xff)
      ..add(_string(echo.message));
    return encodePacket(cmdEcho, payload.toBytes(), version: version);
  }

  static Uint8List encodePacket(
    int command,
    Uint8List payload, {
    int version = 1,
  }) {
    final lengthValue = payload.length + 3;
    return Uint8List.fromList([
      magic,
      version & 0xff,
      command & 0xff,
      ...encodeLengthValue(lengthValue),
      ...payload,
    ]);
  }

  static Uint8List encodeLengthValue(int lengthValue) {
    if (lengthValue < 0 || lengthValue > 0x3fffffff) {
      throw PushProtocolException('包长度越界: $lengthValue');
    }
    var lenOfBytes = 0;
    var cursor = lengthValue >> 6;
    while (cursor > 0) {
      lenOfBytes += 1;
      cursor >>= 8;
    }

    final encoded =
        ((lenOfBytes & 0x03) << ((lenOfBytes * 8) + 6)) |
        (lengthValue & 0x3fffffff);
    final out = <int>[];
    for (var i = lenOfBytes; i >= 0; i--) {
      out.add((encoded >> (i * 8)) & 0xff);
    }
    return Uint8List.fromList(out);
  }

  static int decodeLengthValue(int firstByte, Uint8List extraBytes) {
    final lenOfBytes = (firstByte >> 6) & 0x03;
    if (extraBytes.length != lenOfBytes) {
      throw PushProtocolException(
        '包长度字段不完整: expected=$lenOfBytes actual=${extraBytes.length}',
      );
    }
    var value = firstByte & 0x3f;
    if (lenOfBytes > 0) {
      value <<= lenOfBytes * 8;
      for (var i = 0; i < extraBytes.length; i++) {
        final shift = (lenOfBytes - i - 1) * 8;
        value |= (extraBytes[i] & 0xff) << shift;
      }
    }
    return value;
  }

  static PushPacket decodeFrame(Uint8List header, Uint8List body) {
    if (header.length < 4) {
      throw const PushProtocolException('包头长度不足');
    }
    if (header[0] != magic) {
      throw PushProtocolException('包 magic 错误: ${header[0]}');
    }
    return PushPacket(version: header[1], command: header[2], body: body);
  }

  static PushAuthorizationFeedback decodeAuthorizationFeedback(Uint8List body) {
    final reader = _ByteReader(body);
    final clientId = reader.readString();
    final token = reader.readString();
    final code = reader.readInt16();
    return PushAuthorizationFeedback(
      clientId: clientId,
      token: token,
      code: code,
    );
  }

  static PushErrorFeedback decodeErrorFeedback(Uint8List body) {
    final reader = _ByteReader(body);
    final code = reader.readInt16();
    final message = reader.readString();
    return PushErrorFeedback(code: code, message: message);
  }

  static PushEcho decodeEcho(Uint8List body) {
    final reader = _ByteReader(body);
    final ack = reader.readUint8();
    final message = reader.readString();
    return PushEcho(ack: ack, message: message);
  }

  static List<PushMessageEntry> decodeMessage(Uint8List body) {
    final reader = _ByteReader(body);
    reader.readUint8();
    final count = reader.readUint16();
    final entries = <PushMessageEntry>[];
    for (var i = 0; i < count; i++) {
      final msgId = reader.readInt64();
      final contentLength = reader.readInt32();
      if (contentLength < 0 || contentLength > maxPacketLength) {
        throw PushProtocolException('消息内容长度异常: $contentLength');
      }
      final content = utf8.decode(reader.readBytes(contentLength));
      entries.add(PushMessageEntry(msgId: msgId, content: content));
    }
    return entries;
  }

  static String computeSignature(String securityKey, String deviceId) {
    final digest = Hmac(
      sha256,
      utf8.encode(securityKey),
    ).convert(utf8.encode(deviceId));
    return base64.encode(digest.bytes);
  }

  static Uint8List _string(String value) {
    final bytes = utf8.encode(value);
    if (bytes.length > 0xff) {
      throw PushProtocolException('字符串过长: ${bytes.length} bytes');
    }
    return Uint8List.fromList([bytes.length, ...bytes]);
  }
}

class _ByteReader {
  _ByteReader(this._bytes);

  final Uint8List _bytes;
  var _offset = 0;

  int readUint8() {
    _ensure(1);
    return _bytes[_offset++];
  }

  int readUint16() {
    _ensure(2);
    final value = ByteData.sublistView(
      _bytes,
      _offset,
      _offset + 2,
    ).getUint16(0, Endian.big);
    _offset += 2;
    return value;
  }

  int readInt16() {
    _ensure(2);
    final value = ByteData.sublistView(
      _bytes,
      _offset,
      _offset + 2,
    ).getInt16(0, Endian.big);
    _offset += 2;
    return value;
  }

  int readInt32() {
    _ensure(4);
    final value = ByteData.sublistView(
      _bytes,
      _offset,
      _offset + 4,
    ).getInt32(0, Endian.big);
    _offset += 4;
    return value;
  }

  int readInt64() {
    _ensure(8);
    final value = ByteData.sublistView(
      _bytes,
      _offset,
      _offset + 8,
    ).getInt64(0, Endian.big);
    _offset += 8;
    return value;
  }

  Uint8List readBytes(int length) {
    _ensure(length);
    final value = Uint8List.sublistView(_bytes, _offset, _offset + length);
    _offset += length;
    return value;
  }

  String readString() {
    final length = readUint8();
    return utf8.decode(readBytes(length));
  }

  void _ensure(int length) {
    if (_offset + length > _bytes.length) {
      throw const PushProtocolException('包内容提前结束');
    }
  }
}

class _ByteWriter {
  final _builder = BytesBuilder(copy: false);

  void writeUint8(int value) => _builder.addByte(value & 0xff);

  void writeUint16(int value) {
    final bytes = ByteData(2)..setUint16(0, value, Endian.big);
    _builder.add(bytes.buffer.asUint8List());
  }

  void writeInt64(int value) {
    final bytes = ByteData(8)..setInt64(0, value, Endian.big);
    _builder.add(bytes.buffer.asUint8List());
  }

  Uint8List takeBytes() => _builder.takeBytes();
}
