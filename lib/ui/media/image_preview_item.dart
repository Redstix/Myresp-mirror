import 'package:flutter/foundation.dart';

@immutable
class ImagePreviewItem {
  const ImagePreviewItem({
    required this.id,
    required this.url,
    this.width = 0,
    this.height = 0,
  });

  final String id;
  final String url;
  final int width;
  final int height;
}
