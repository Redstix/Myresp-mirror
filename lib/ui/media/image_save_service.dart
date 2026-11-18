import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;

enum ImageSaveTarget { gallery, file }

class ImageSaveResult {
  const ImageSaveResult._({
    required this.target,
    this.path,
    this.cancelled = false,
  });

  const ImageSaveResult.gallery() : this._(target: ImageSaveTarget.gallery);

  const ImageSaveResult.file(String path)
    : this._(target: ImageSaveTarget.file, path: path);

  const ImageSaveResult.cancelled()
    : this._(target: ImageSaveTarget.file, cancelled: true);

  final ImageSaveTarget target;
  final String? path;
  final bool cancelled;
}

abstract class ImageSaveService {
  const ImageSaveService();

  Future<ImageSaveResult> saveNetworkImage(String url);
}

class PlatformImageSaveService extends ImageSaveService {
  PlatformImageSaveService({
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 20),
    GalleryBytesSaver? gallerySaver,
    FileBytesSaver? fileSaver,
  }) : _httpClient = httpClient ?? http.Client(),
       _ownsHttpClient = httpClient == null,
       _gallerySaver = gallerySaver ?? _saveBytesToGallery,
       _fileSaver = fileSaver ?? _saveBytesToFile;

  final Duration timeout;
  final http.Client _httpClient;
  final bool _ownsHttpClient;
  final GalleryBytesSaver _gallerySaver;
  final FileBytesSaver _fileSaver;

  @override
  Future<ImageSaveResult> saveNetworkImage(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw const ImageSaveException('图片链接无效');
    }

    final response = await _download(uri);
    final fileName = _fileNameFor(uri, response);
    if (_savesToGallery) {
      await _gallerySaver(response.bytes, _nameWithoutExtension(fileName));
      return const ImageSaveResult.gallery();
    }

    final path = await _fileSaver(response.bytes, fileName);
    if (path == null) return const ImageSaveResult.cancelled();
    return ImageSaveResult.file(path);
  }

  Future<_DownloadedImage> _download(Uri uri) async {
    final http.Response response;
    try {
      response = await _httpClient.get(uri).timeout(timeout);
    } on TimeoutException {
      throw const ImageSaveException('图片下载超时');
    } on http.ClientException catch (error) {
      throw ImageSaveException('图片下载失败: ${error.message}');
    }

    if (response.statusCode != 200) {
      throw ImageSaveException('图片下载失败: HTTP ${response.statusCode}');
    }
    if (response.bodyBytes.isEmpty) {
      throw const ImageSaveException('图片内容为空');
    }
    return _DownloadedImage(
      bytes: response.bodyBytes,
      contentType: response.headers['content-type'] ?? '',
    );
  }

  bool get _savesToGallery {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  void close() {
    if (_ownsHttpClient) _httpClient.close();
  }
}

typedef GalleryBytesSaver = Future<void> Function(Uint8List bytes, String name);
typedef FileBytesSaver =
    Future<String?> Function(Uint8List bytes, String fileName);

class ImageSaveException implements Exception {
  const ImageSaveException(this.message);

  final String message;

  @override
  String toString() => message;
}

class _DownloadedImage {
  const _DownloadedImage({required this.bytes, required this.contentType});

  final Uint8List bytes;
  final String contentType;
}

Future<void> _saveBytesToGallery(Uint8List bytes, String name) async {
  final granted = await Gal.hasAccess() || await Gal.requestAccess();
  if (!granted) {
    throw const ImageSaveException('没有相册访问权限');
  }
  try {
    await Gal.putImageBytes(bytes, name: name);
  } on GalException catch (error) {
    throw ImageSaveException(_messageForGalError(error));
  }
}

Future<String?> _saveBytesToFile(Uint8List bytes, String fileName) {
  return FilePicker.platform.saveFile(
    dialogTitle: '保存图片',
    fileName: fileName,
    type: FileType.image,
    allowedExtensions: const ['jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp'],
    bytes: bytes,
  );
}

String _messageForGalError(GalException error) {
  return switch (error.type) {
    GalExceptionType.accessDenied => '没有相册访问权限',
    GalExceptionType.notEnoughSpace => '存储空间不足',
    GalExceptionType.notSupportedFormat => '不支持的图片格式',
    GalExceptionType.unexpected => '保存图片失败',
  };
}

String _fileNameFor(Uri uri, _DownloadedImage image) {
  final rawName = uri.pathSegments.isEmpty ? '' : uri.pathSegments.last;
  final decoded = rawName.isEmpty ? '' : Uri.decodeComponent(rawName);
  final sanitized = decoded.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_').trim();
  final base = sanitized.isEmpty
      ? 'resp_image_${DateTime.now().millisecondsSinceEpoch}'
      : sanitized;
  if (_knownImageExtension(base).isNotEmpty) return base;
  return '$base${_extensionFromContentType(image.contentType)}';
}

String _nameWithoutExtension(String fileName) {
  final dot = fileName.lastIndexOf('.');
  if (dot <= 0) return fileName;
  return fileName.substring(0, dot);
}

String _knownImageExtension(String fileName) {
  final lower = fileName.toLowerCase();
  for (final extension in const [
    '.jpg',
    '.jpeg',
    '.png',
    '.gif',
    '.webp',
    '.bmp',
  ]) {
    if (lower.endsWith(extension)) return extension;
  }
  return '';
}

String _extensionFromContentType(String contentType) {
  final normalized = contentType.toLowerCase();
  if (normalized.contains('png')) return '.png';
  if (normalized.contains('gif')) return '.gif';
  if (normalized.contains('webp')) return '.webp';
  if (normalized.contains('bmp')) return '.bmp';
  return '.jpg';
}
