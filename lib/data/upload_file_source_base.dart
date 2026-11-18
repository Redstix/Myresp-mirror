import 'dart:async';
import 'dart:math' as math;

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'upload_progress.dart';

abstract interface class UploadFileSource {
  String get fileName;

  Future<int> length();

  Future<String> md5Upper();

  Future<http.MultipartFile> toMultipartFile(
    String field, {
    UploadProgressCallback? onProgress,
  });
}

class BytesUploadFileSource implements UploadFileSource {
  const BytesUploadFileSource({required this.fileName, required this.bytes});

  @override
  final String fileName;

  final List<int> bytes;

  @override
  Future<int> length() async => bytes.length;

  @override
  Future<String> md5Upper() async {
    return md5.convert(bytes).toString().toUpperCase();
  }

  @override
  Future<http.MultipartFile> toMultipartFile(
    String field, {
    UploadProgressCallback? onProgress,
  }) async {
    return http.MultipartFile(
      field,
      trackUploadProgress(
        _chunkBytes(bytes),
        totalBytes: bytes.length,
        onProgress: onProgress,
      ),
      bytes.length,
      filename: fileName,
    );
  }
}

Stream<List<int>> trackUploadProgress(
  Stream<List<int>> stream, {
  required int totalBytes,
  UploadProgressCallback? onProgress,
}) {
  if (onProgress == null) return stream;
  var sentBytes = 0;
  return stream.transform(
    StreamTransformer.fromHandlers(
      handleData: (chunk, sink) {
        sentBytes = math.min(totalBytes, sentBytes + chunk.length);
        onProgress(
          UploadProgress(sentBytes: sentBytes, totalBytes: totalBytes),
        );
        sink.add(chunk);
      },
    ),
  );
}

Stream<List<int>> _chunkBytes(List<int> bytes) async* {
  const chunkSize = 64 * 1024;
  for (var offset = 0; offset < bytes.length; offset += chunkSize) {
    final end = math.min(offset + chunkSize, bytes.length);
    yield bytes.sublist(offset, end);
  }
}
