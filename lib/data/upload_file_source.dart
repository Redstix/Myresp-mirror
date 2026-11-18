import 'upload_file_source_base.dart';
import 'upload_file_source_stub.dart'
    if (dart.library.io) 'upload_file_source_io.dart'
    as platform;

export 'upload_file_source_base.dart';
export 'upload_progress.dart';

UploadFileSource uploadFileSourceFromPicker({
  required String fileName,
  String? path,
  List<int>? bytes,
}) {
  return platform.createUploadFileSource(
    fileName: fileName,
    path: path,
    bytes: bytes,
  );
}

UploadFileSource uploadFileSourceFromBytes({
  required String fileName,
  required List<int> bytes,
}) {
  return BytesUploadFileSource(fileName: fileName, bytes: bytes);
}
