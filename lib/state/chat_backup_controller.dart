import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../data/chat_backup.dart';

enum ChatBackupStatus { idle, picking, exporting, importing, failed }

typedef ChatBackupPicker = Future<Uint8List?> Function();
typedef ChatBackupSaver =
    Future<String?> Function(Uint8List bytes, String fileName);

class PendingChatBackup {
  const PendingChatBackup({required this.bytes, required this.inspection});

  final Uint8List bytes;
  final ChatBackupInspection inspection;
}

class ChatBackupSaveResult {
  const ChatBackupSaveResult({
    required this.export,
    required this.path,
    required this.cancelled,
  });

  final ChatBackupExport export;
  final String? path;
  final bool cancelled;
}

class ChatBackupController extends ChangeNotifier {
  ChatBackupController({
    required ChatBackupService service,
    ChatBackupPicker? picker,
    ChatBackupSaver? saver,
  }) : _service = service,
       _picker = picker ?? _pickBackupBytes,
       _saver = saver ?? _saveBackupBytes;

  final ChatBackupService _service;
  final ChatBackupPicker _picker;
  final ChatBackupSaver _saver;

  ChatBackupStatus status = ChatBackupStatus.idle;
  String? error;
  String progressLabel = '';
  double progress = 0;

  bool get isBusy =>
      status == ChatBackupStatus.picking ||
      status == ChatBackupStatus.exporting ||
      status == ChatBackupStatus.importing;

  Future<PendingChatBackup?> pickBackup() async {
    if (isBusy) return null;
    _setStatus(ChatBackupStatus.picking, label: '正在选择备份文件');
    try {
      final bytes = await _picker();
      if (bytes == null) {
        _setStatus(ChatBackupStatus.idle);
        return null;
      }
      final inspection = _service.inspect(bytes);
      _setStatus(ChatBackupStatus.idle);
      return PendingChatBackup(bytes: bytes, inspection: inspection);
    } catch (caught) {
      _fail(caught);
      return null;
    }
  }

  Future<ChatBackupSaveResult?> exportAccount(int accountUserId) async {
    if (isBusy) return null;
    _setStatus(ChatBackupStatus.exporting, label: '正在准备备份');
    try {
      final export = await _service.exportAccount(
        accountUserId: accountUserId,
        onProgress: _updateProgress,
      );
      _updateProgress('请选择备份保存位置', 1);
      final path = await _saver(export.bytes, export.fileName);
      final cancelled = !kIsWeb && path == null;
      _setStatus(ChatBackupStatus.idle);
      return ChatBackupSaveResult(
        export: export,
        path: path,
        cancelled: cancelled,
      );
    } catch (caught) {
      _fail(caught);
      return null;
    }
  }

  Future<ChatBackupImportResult?> importBackup(
    PendingChatBackup pending, {
    bool makeCurrent = false,
  }) async {
    if (isBusy) return null;
    _setStatus(ChatBackupStatus.importing, label: '正在恢复聊天记录');
    try {
      final result = await _service.importBackup(
        bytes: pending.bytes,
        makeCurrent: makeCurrent,
        onProgress: _updateProgress,
      );
      _setStatus(ChatBackupStatus.idle);
      return result;
    } catch (caught) {
      _fail(caught);
      return null;
    }
  }

  void clearError() {
    if (status != ChatBackupStatus.failed && error == null) return;
    _setStatus(ChatBackupStatus.idle);
  }

  void _updateProgress(String label, double value) {
    progressLabel = label;
    progress = value.clamp(0, 1).toDouble();
    notifyListeners();
  }

  void _setStatus(
    ChatBackupStatus next, {
    String label = '',
    double value = 0,
  }) {
    status = next;
    error = null;
    progressLabel = label;
    progress = value;
    notifyListeners();
  }

  void _fail(Object caught) {
    status = ChatBackupStatus.failed;
    error = caught is ChatBackupException ? caught.message : caught.toString();
    progressLabel = '';
    progress = 0;
    notifyListeners();
  }
}

Future<Uint8List?> _pickBackupBytes() async {
  final result = await FilePicker.platform.pickFiles(
    dialogTitle: '选择聊天记录备份',
    type: FileType.custom,
    allowedExtensions: const [chatBackupExtension],
    allowMultiple: false,
    withData: true,
  );
  return result?.files.single.bytes;
}

Future<String?> _saveBackupBytes(Uint8List bytes, String fileName) {
  return FilePicker.platform.saveFile(
    dialogTitle: '保存聊天记录备份',
    fileName: fileName,
    type: FileType.custom,
    allowedExtensions: const [chatBackupExtension],
    bytes: bytes,
  );
}
