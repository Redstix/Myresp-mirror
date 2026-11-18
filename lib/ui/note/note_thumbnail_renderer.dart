import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../data/note_strokes.dart';
import 'note_stroke_renderer.dart';

class NoteThumbnailRenderer {
  const NoteThumbnailRenderer();

  static const _renderer = NoteStrokeRenderer();

  Future<NoteThumbnail> render({
    required NoteStrokeDocument document,
    required Size canvasSize,
    required double pixelRatio,
    Uint8List? backgroundBytes,
  }) async {
    final ratio = pixelRatio.clamp(1.0, 2.5).toDouble();
    final logicalSize = _logicalSize(document, canvasSize);
    final imageWidth = (logicalSize.width * ratio).round().clamp(1, 4096);
    final imageHeight = (logicalSize.height * ratio).round().clamp(1, 4096);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(
      recorder,
      Rect.fromLTWH(0, 0, imageWidth.toDouble(), imageHeight.toDouble()),
    );
    canvas.scale(ratio, ratio);
    final background = await _decodeImage(backgroundBytes);
    try {
      canvas.drawColor(const Color(0xFFFFFFFF), BlendMode.src);
      if (background != null) {
        paintImage(
          canvas: canvas,
          rect: Offset.zero & logicalSize,
          image: background,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
        );
      }
      _renderer.paint(canvas, document.strokes);
    } finally {
      background?.dispose();
    }

    final picture = recorder.endRecording();
    final image = await picture.toImage(imageWidth, imageHeight);
    picture.dispose();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final data = bytes?.buffer.asUint8List();
    if (data == null || data.isEmpty) {
      throw StateError('empty note thumbnail');
    }
    return NoteThumbnail(bytes: data, width: imageWidth, height: imageHeight);
  }

  Size _logicalSize(NoteStrokeDocument document, Size fallback) {
    final documentSize = document.canvasSize;
    if (documentSize.width > 0 && documentSize.height > 0) {
      return documentSize;
    }
    return Size(
      fallback.width <= 0 ? 480 : fallback.width,
      fallback.height <= 0 ? 640 : fallback.height,
    );
  }

  Future<ui.Image?> _decodeImage(Uint8List? bytes) async {
    if (bytes == null || bytes.isEmpty) return null;
    final codec = await ui.instantiateImageCodec(bytes);
    ui.FrameInfo? frame;
    try {
      frame = await codec.getNextFrame();
      return frame.image;
    } finally {
      codec.dispose();
    }
  }
}

class NoteThumbnail {
  const NoteThumbnail({
    required this.bytes,
    required this.width,
    required this.height,
  });

  final Uint8List bytes;
  final int width;
  final int height;
}
