import 'upload_file_source_base.dart';

UploadFileSource createUploadFileSource({
  required String fileName,
  String? path,
  List<int>? bytes,
}) {
  final data = bytes;
  if (data != null) {
    return BytesUploadFileSource(fileName: fileName, bytes: data);
  }
  throw StateError('当前平台未返回文件内容');
}
