import 'dart:typed_data';

import 'package:fc_native_video_thumbnail/fc_native_video_thumbnail.dart';
import 'package:fc_native_video_thumbnail/fc_native_video_thumbnail_platform_interface.dart'
    show FcVideoThumbnailTime, FcVideoThumbnailTimeUnit;

import '../core/app_logger.dart';

class GeneratedVideoThumbnail {
  const GeneratedVideoThumbnail({required this.fileName, required this.bytes});

  final String fileName;
  final Uint8List bytes;
}

class VideoThumbnailException implements Exception {
  const VideoThumbnailException(this.message);

  final String message;

  @override
  String toString() => message;
}

class VideoThumbnailGenerator {
  VideoThumbnailGenerator({
    FcNativeVideoThumbnail? plugin,
    this.maxWidth = 640,
    this.maxHeight = 640,
    this.quality = 88,
  }) : _plugin = plugin ?? FcNativeVideoThumbnail();

  final FcNativeVideoThumbnail _plugin;
  final int maxWidth;
  final int maxHeight;
  final int quality;

  Future<GeneratedVideoThumbnail> generate(
    String path, {
    String? sourceFileName,
  }) async {
    final normalizedPath = path.trim();
    if (normalizedPath.isEmpty) {
      throw const VideoThumbnailException('当前平台未返回视频路径，无法生成缩略图');
    }

    AppLogger.media(
      'Generating video thumbnail path=$normalizedPath '
      'max=${maxWidth}x$maxHeight quality=$quality',
    );

    try {
      final bytes = await _plugin.saveThumbnailToBytes(
        srcFile: normalizedPath,
        srcFileUri: _hasExplicitScheme(normalizedPath),
        width: maxWidth,
        height: maxHeight,
        format: 'jpeg',
        quality: quality,
        at: FcVideoThumbnailTime(0, FcVideoThumbnailTimeUnit.microseconds),
      );
      if (bytes == null || bytes.isEmpty) {
        throw const VideoThumbnailException('视频缩略图生成失败，请重试或选择其他视频');
      }
      AppLogger.media(
        'Video thumbnail generated path=$normalizedPath bytes=${bytes.length}',
      );
      return GeneratedVideoThumbnail(
        fileName: _thumbnailFileName(sourceFileName ?? normalizedPath),
        bytes: bytes,
      );
    } on VideoThumbnailException {
      rethrow;
    } catch (error, stackTrace) {
      AppLogger.media(
        'Video thumbnail generation failed path=$normalizedPath',
        error: error,
        stackTrace: stackTrace,
      );
      throw const VideoThumbnailException('视频缩略图生成失败，请重试或选择其他视频');
    }
  }

  bool _hasExplicitScheme(String path) {
    return RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*://').hasMatch(path);
  }

  String _thumbnailFileName(String path) {
    final normalized = path.replaceAll('\\', '/');
    final parts = normalized.split('/').where((part) => part.isNotEmpty);
    final name = parts.isEmpty ? 'video' : parts.last;
    final dot = name.lastIndexOf('.');
    final base = (dot > 0 ? name.substring(0, dot) : name).trim();
    return '${base.isEmpty ? 'video' : base}_thumb.jpg';
  }
}
