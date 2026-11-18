import '../data/upload_progress.dart';
import 'conversation_controller.dart' show LoadStatus;

/// 通用的「加载状态 + 错误信息」对。
///
/// 用于替换散落在 [AppController] 里成对出现的 `xxxStatus` / `xxxError`
/// 字段（如 `messagesStatus`+`messagesError`、`sendStatus`+`sendError`、
/// `threadSettingsStatus`+`threadSettingsError` 等），保证状态与错误信息
/// 始终一起更新，避免出现「错误信息残留在已恢复的状态上」的时序问题。
class OpState {
  const OpState._(this.status, this.error);

  const OpState.idle() : this._(LoadStatus.idle, null);
  const OpState.loading() : this._(LoadStatus.loading, null);
  const OpState.refreshing() : this._(LoadStatus.refreshing, null);
  const OpState.failed(String message) : this._(LoadStatus.failed, message);

  final LoadStatus status;
  final String? error;

  bool get isLoading => status == LoadStatus.loading;
  bool get isRefreshing => status == LoadStatus.refreshing;
  bool get isBusy => isLoading || isRefreshing;
  bool get hasFailed => status == LoadStatus.failed;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is OpState && other.status == status && other.error == error;

  @override
  int get hashCode => Object.hash(status, error);

  @override
  String toString() => 'OpState($status${error == null ? '' : ', $error'})';
}

/// 文件上传的状态三元组：状态 + 文案 + 进度。
///
/// 替换 [AppController] 中一起更新的 `uploadStatus` / `uploadMessage` /
/// `uploadProgress` 三个字段。
class UploadState {
  const UploadState({
    this.status = LoadStatus.idle,
    this.message,
    this.progress,
  });

  const UploadState.idle() : this();
  const UploadState.loading({String? message, UploadProgress? progress})
    : this(status: LoadStatus.loading, message: message, progress: progress);
  const UploadState.failed(String message)
    : this(status: LoadStatus.failed, message: message);

  final LoadStatus status;
  final String? message;
  final UploadProgress? progress;

  bool get isUploading => status == LoadStatus.loading;
  bool get hasFailed => status == LoadStatus.failed;

  UploadState withProgress(UploadProgress progress) =>
      UploadState(status: status, message: message, progress: progress);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is UploadState &&
          other.status == status &&
          other.message == message &&
          other.progress == progress;

  @override
  int get hashCode => Object.hash(status, message, progress);

  @override
  String toString() =>
      'UploadState($status${message == null ? '' : ', $message'}'
      '${progress == null ? '' : ', $progress'})';
}
