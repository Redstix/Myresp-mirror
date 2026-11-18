import 'dart:math' as math;

class UploadProgress {
  const UploadProgress({
    required this.sentBytes,
    required this.totalBytes,
    this.label = '',
  });

  final int sentBytes;
  final int totalBytes;
  final String label;

  double get fraction {
    if (totalBytes <= 0) return 0;
    return (sentBytes / totalBytes).clamp(0, 1).toDouble();
  }

  int get percent => math.min(100, math.max(0, (fraction * 100).round()));

  UploadProgress copyWith({int? sentBytes, int? totalBytes, String? label}) {
    return UploadProgress(
      sentBytes: sentBytes ?? this.sentBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      label: label ?? this.label,
    );
  }
}

typedef UploadProgressCallback = void Function(UploadProgress progress);
