import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/data/upload_file_source.dart';

void main() {
  test('picker upload source prefers file path on IO platforms', () async {
    final directory = await Directory.systemTemp.createTemp('resp_upload_');
    addTearDown(() => directory.delete(recursive: true));
    final file = File('${directory.path}/video.mp4');
    await file.writeAsBytes(utf8.encode('abc'));

    final source = uploadFileSourceFromPicker(
      fileName: 'video.mp4',
      path: file.path,
      bytes: utf8.encode('fallback'),
    );

    expect(await source.length(), 3);
    expect(await source.md5Upper(), '900150983CD24FB0D6963F7D28E17F72');

    final multipart = await source.toMultipartFile('files');
    expect(multipart.field, 'files');
    expect(multipart.filename, 'video.mp4');
    expect(multipart.length, 3);
    expect(await multipart.finalize().bytesToString(), 'abc');
  });

  test(
    'picker upload source falls back to bytes when path is unavailable',
    () async {
      final source = uploadFileSourceFromPicker(
        fileName: 'video.mp4',
        bytes: utf8.encode('abc'),
      );

      expect(await source.length(), 3);
      expect(await source.md5Upper(), '900150983CD24FB0D6963F7D28E17F72');
      expect(
        await (await source.toMultipartFile(
          'files',
        )).finalize().bytesToString(),
        'abc',
      );
    },
  );

  test(
    'multipart file reports byte progress while stream is consumed',
    () async {
      final source = uploadFileSourceFromBytes(
        fileName: 'a.bin',
        bytes: List<int>.generate(128 * 1024 + 1, (index) => index % 256),
      );
      final progresses = <int>[];

      final multipart = await source.toMultipartFile(
        'files',
        onProgress: (progress) => progresses.add(progress.sentBytes),
      );
      await multipart.finalize().drain<void>();

      expect(progresses, isNotEmpty);
      expect(progresses.last, await source.length());
      expect(progresses.length, greaterThan(1));
    },
  );
}
