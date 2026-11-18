import 'dart:math' as math;

import 'package:flutter/widgets.dart';

class NoteCanvasViewTransform {
  const NoteCanvasViewTransform._({
    required this.canvasSize,
    required this.viewportSize,
    required this.matrix,
  });

  static const minScaleFactor = 1.0;
  static const maxScaleFactor = 6.0;

  final Size canvasSize;
  final Size viewportSize;
  final Matrix4 matrix;

  factory NoteCanvasViewTransform.fit({
    required Size canvasSize,
    required Size viewportSize,
  }) {
    final viewport = _normalizedViewport(viewportSize);
    final scale = _fitScale(canvasSize, viewport);
    return NoteCanvasViewTransform._create(
      canvasSize: canvasSize,
      viewportSize: viewport,
      translation: Offset(
        (viewport.width - canvasSize.width * scale) / 2,
        (viewport.height - canvasSize.height * scale) / 2,
      ),
      scale: scale,
    );
  }

  NoteCanvasViewTransform sync({
    required Size canvasSize,
    required Size viewportSize,
  }) {
    final viewport = _normalizedViewport(viewportSize);
    if (canvasSize != this.canvasSize) {
      return NoteCanvasViewTransform.fit(
        canvasSize: canvasSize,
        viewportSize: viewport,
      );
    }
    if (viewport == this.viewportSize) return this;

    final oldFitScale = _fitScale(this.canvasSize, this.viewportSize);
    final scaleFactor = oldFitScale > 0 ? scale / oldFitScale : 1.0;
    final nextFitScale = _fitScale(canvasSize, viewport);
    final nextScale = (nextFitScale * scaleFactor)
        .clamp(nextFitScale * minScaleFactor, nextFitScale * maxScaleFactor)
        .toDouble();
    return NoteCanvasViewTransform._create(
      canvasSize: canvasSize,
      viewportSize: viewport,
      translation: _constrainTranslation(
        translation,
        nextScale,
        canvasSize,
        viewport,
      ),
      scale: nextScale,
    );
  }

  NoteCanvasViewTransform translatedTo(Offset nextTranslation) {
    return NoteCanvasViewTransform._create(
      canvasSize: canvasSize,
      viewportSize: viewportSize,
      translation: _constrainTranslation(
        nextTranslation,
        scale,
        canvasSize,
        viewportSize,
      ),
      scale: scale,
    );
  }

  NoteCanvasViewTransform zoomBy(double factor, {required Offset focal}) {
    final nextScale = (scale * factor).clamp(minScale, maxScale).toDouble();
    return scaleAround(
      scale: nextScale,
      viewportFocal: focal,
      contentFocal: toCanvasPoint(focal),
    );
  }

  NoteCanvasViewTransform scaleAround({
    required double scale,
    required Offset viewportFocal,
    required Offset contentFocal,
  }) {
    final nextScale = scale.clamp(minScale, maxScale).toDouble();
    return NoteCanvasViewTransform._create(
      canvasSize: canvasSize,
      viewportSize: viewportSize,
      translation: _constrainTranslation(
        Offset(
          viewportFocal.dx - contentFocal.dx * nextScale,
          viewportFocal.dy - contentFocal.dy * nextScale,
        ),
        nextScale,
        canvasSize,
        viewportSize,
      ),
      scale: nextScale,
    );
  }

  Offset toCanvasPoint(Offset viewportPoint) {
    final inverse = Matrix4.inverted(matrix);
    final point = MatrixUtils.transformPoint(inverse, viewportPoint);
    return Offset(
      point.dx.clamp(0.0, canvasSize.width).toDouble(),
      point.dy.clamp(0.0, canvasSize.height).toDouble(),
    );
  }

  double get scale {
    final values = matrix.storage;
    final scaleX = math.sqrt(values[0] * values[0] + values[1] * values[1]);
    final scaleY = math.sqrt(values[4] * values[4] + values[5] * values[5]);
    return math.max(scaleX, scaleY);
  }

  double get fitScale => _fitScale(canvasSize, viewportSize);

  double get minScale => fitScale * minScaleFactor;

  double get maxScale => fitScale * maxScaleFactor;

  Offset get translation => Offset(matrix.storage[12], matrix.storage[13]);

  static Size viewportSizeFor(
    BoxConstraints constraints, {
    required Size fallback,
  }) {
    final width = constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : fallback.width;
    final height = constraints.maxHeight.isFinite
        ? constraints.maxHeight
        : fallback.height;
    return Size(math.max(1, width), math.max(1, height));
  }

  static NoteCanvasViewTransform _create({
    required Size canvasSize,
    required Size viewportSize,
    required Offset translation,
    required double scale,
  }) {
    return NoteCanvasViewTransform._(
      canvasSize: canvasSize,
      viewportSize: viewportSize,
      matrix: Matrix4.identity()
        ..translateByDouble(translation.dx, translation.dy, 0, 1)
        ..scaleByDouble(scale, scale, 1, 1),
    );
  }

  static double _fitScale(Size canvasSize, Size viewportSize) {
    if (canvasSize.width <= 0 ||
        canvasSize.height <= 0 ||
        viewportSize.width <= 0 ||
        viewportSize.height <= 0) {
      return 1;
    }
    return math.min(
      viewportSize.width / canvasSize.width,
      viewportSize.height / canvasSize.height,
    );
  }

  static Offset _constrainTranslation(
    Offset translation,
    double scale,
    Size canvasSize,
    Size viewportSize,
  ) {
    final contentWidth = canvasSize.width * scale;
    final contentHeight = canvasSize.height * scale;
    final dx = contentWidth <= viewportSize.width
        ? (viewportSize.width - contentWidth) / 2
        : translation.dx
              .clamp(viewportSize.width - contentWidth, 0.0)
              .toDouble();
    final dy = contentHeight <= viewportSize.height
        ? (viewportSize.height - contentHeight) / 2
        : translation.dy
              .clamp(viewportSize.height - contentHeight, 0.0)
              .toDouble();
    return Offset(dx, dy);
  }

  static Size _normalizedViewport(Size viewportSize) {
    return Size(
      math.max(1, viewportSize.width.isFinite ? viewportSize.width : 0),
      math.max(1, viewportSize.height.isFinite ? viewportSize.height : 0),
    );
  }
}
