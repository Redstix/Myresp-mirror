import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/core/xy_constants.dart';
import 'package:my_resp/data/realtime/push_tcp_protocol.dart';

void main() {
  test('matches original push signature algorithm', () {
    expect(
      PushTcpProtocol.computeSignature(
        XYConstants.pushSecurityKey,
        'RXXXXXXXXXX',
      ),
      'hw4Ko7Y0Co3EL0CEdRtfXsgihePEVhJqa9Li20+D5os=',
    );
  });

  test('encodes authorization packet with variable length body', () {
    final packet = PushTcpProtocol.buildAuthorization(
      accessKey: XYConstants.pushAccessKey,
      securityKey: XYConstants.pushSecurityKey,
      deviceId: 'device',
      userId: 7,
      tags: 'device',
    );

    expect(packet[0], PushTcpProtocol.magic);
    expect(packet[1], PushTcpProtocol.version);
    expect(packet[2], PushTcpProtocol.cmdAuthorization);
    final extraLengthSize = (packet[3] >> 6) & 3;
    final lengthValue = PushTcpProtocol.decodeLengthValue(
      packet[3],
      Uint8List.fromList(packet.sublist(4, 4 + extraLengthSize)),
    );
    expect(lengthValue, packet.length - (1 + extraLengthSize));
  });

  test('decodes message command and encodes message feedback', () {
    final content = jsonEncode({'userId': '7', 'payload': '{}'});
    final contentBytes = utf8.encode(content);
    final body = BytesBuilder()
      ..addByte(1)
      ..add([0, 1])
      ..add(_int64(123))
      ..add(_int32(contentBytes.length))
      ..add(contentBytes);

    final entries = PushTcpProtocol.decodeMessage(body.toBytes());
    final feedback = PushTcpProtocol.buildMessageFeedback([
      entries.single.msgId,
    ]);

    expect(entries.single.msgId, 123);
    expect(entries.single.content, content);
    expect(feedback[2], PushTcpProtocol.cmdMessageFeedback);
  });

  test('treats original auth feedback success codes as success', () {
    expect(
      const PushAuthorizationFeedback(
        clientId: '@device',
        token: '',
        code: 100,
      ).success,
      isTrue,
    );
    expect(
      const PushAuthorizationFeedback(
        clientId: '@device',
        token: '',
        code: 101,
      ).success,
      isTrue,
    );
    expect(
      const PushAuthorizationFeedback(
        clientId: '@device',
        token: '',
        code: 201,
      ).success,
      isFalse,
    );
  });
}

List<int> _int32(int value) {
  final bytes = ByteData(4)..setInt32(0, value, Endian.big);
  return bytes.buffer.asUint8List();
}

List<int> _int64(int value) {
  final bytes = ByteData(8)..setInt64(0, value, Endian.big);
  return bytes.buffer.asUint8List();
}
