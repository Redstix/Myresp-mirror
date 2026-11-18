import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'upload_file_source_base.dart';
import 'upload_progress.dart';

UploadFileSource createUploadFileSource({
  required String fileName,
  String? path,
  List<int>? bytes,
}) {
  final filePath = path?.trim();
  if (filePath != null && filePath.isNotEmpty) {
    return PathUploadFileSource(fileName: fileName, path: filePath);
  }
  final data = bytes;
  if (data != null) {
    return BytesUploadFileSource(fileName: fileName, bytes: data);
  }
  throw StateError('当前平台未返回文件内容');
}

class PathUploadFileSource implements UploadFileSource {
  const PathUploadFileSource({required this.fileName, required this.path});

  @override
  final String fileName;

  final String path;

  File get _file => File(path);

  @override
  Future<int> length() => _file.length();

  @override
  Future<String> md5Upper() async {
    final digest = await md5.bind(_file.openRead()).first;
    return digest.toString().toUpperCase();
  }

  @override
  Future<http.MultipartFile> toMultipartFile(
    String field, {
    UploadProgressCallback? onProgress,
  }) async {
    final fileLength = await length();
    return http.MultipartFile(
      field,
      trackUploadProgress(
        _file.openRead(),
        totalBytes: fileLength,
        onProgress: onProgress,
      ),
      fileLength,
      filename: fileName,
    );
  }
}
