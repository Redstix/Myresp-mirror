class XYApiException implements Exception {
  const XYApiException(this.message, {this.statusCode, this.uri});

  final String message;
  final int? statusCode;
  final Uri? uri;

  @override
  String toString() {
    final code = statusCode == null ? '' : 'HTTP $statusCode ';
    final target = uri == null ? '' : '\n$uri';
    return '$code$message$target';
  }
}
