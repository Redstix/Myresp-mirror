import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'note_canvas_controller.dart';
import 'note_canvas_view_transform.dart';
import 'note_stroke_painter.dart';

class NoteCanvas extends StatefulWidget {
  const NoteCanvas({
    super.key,
    required this.controller,
    required this.size,
    this.backgroundBytes,
    this.backgroundFit = BoxFit.contain,
  });

  final NoteDrawingController controller;
  final Size size;
  final Uint8List? backgroundBytes;
  final BoxFit backgroundFit;

  @override
  State<NoteCanvas> createState() => _NoteCanvasState();
}

class _NoteCanvasState extends State<NoteCanvas> {
  final _pointers = <int, Offset>{};
  NoteCanvasViewTransform? _viewTransform;
  var _suppressDrawingUntilUp = false;
  int? _drawingPointer;
  int? _panPointer;
  Offset? _panStartPosition;
  Offset? _panStartTranslation;
  Offset? _gestureContentFocal;
  double _gestureStartScale = 1;
  double _gestureStartDistance = 1;

  @override
  void dispose() {
    widget.controller.endStroke();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewport = NoteCanvasViewTransform.viewportSizeFor(
          constraints,
          fallback: widget.size,
        );
        final viewTransform = _ensureTransform(viewport);
        return Stack(
          children: [
            Positioned.fill(
              child: Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: _handlePointerDown,
                onPointerMove: (event) => _handlePointerMove(event, viewport),
                onPointerSignal: (event) =>
                    _handlePointerSignal(event, viewport),
                onPointerUp: (event) => _handlePointerEnd(event.pointer),
                onPointerCancel: (event) => _handlePointerEnd(event.pointer),
                child: ClipRect(
                  child: Stack(
                    children: [
                      Transform(
                        transform: viewTransform.matrix,
                        child: OverflowBox(
                          alignment: Alignment.topLeft,
                          minWidth: widget.size.width,
                          maxWidth: widget.size.width,
                          minHeight: widget.size.height,
                          maxHeight: widget.size.height,
                          child: _NoteCanvasSurface(
                            controller: widget.controller,
                            size: widget.size,
                            backgroundBytes: widget.backgroundBytes,
                            backgroundFit: widget.backgroundFit,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: 12,
              bottom: 12,
              child: _CanvasZoomControls(
                onZoomIn: () => _zoomBy(1.25, viewport),
                onZoomOut: () => _zoomBy(0.8, viewport),
                onReset: () => setState(() {
                  _viewTransform = NoteCanvasViewTransform.fit(
                    canvasSize: widget.size,
                    viewportSize: viewport,
                  );
                }),
              ),
            ),
          ],
        );
      },
    );
  }

  void _handlePointerDown(PointerDownEvent event) {
    final pointer = event.pointer;
    final position = event.localPosition;
    _pointers[pointer] = position;
    if (_isDesktopPan(event)) {
      _beginPan(pointer, position);
      return;
    }
    if (_pointers.length >= 2) {
      _suppressDrawingUntilUp = true;
      _drawingPointer = null;
      widget.controller.cancelActiveStroke();
      _startTransformGesture();
      return;
    }
    if (_suppressDrawingUntilUp) return;
    _drawingPointer = pointer;
    widget.controller.startStroke(_toCanvasPoint(position));
  }

  void _handlePointerMove(PointerMoveEvent event, Size viewport) {
    final pointer = event.pointer;
    final position = event.localPosition;
    if (!_pointers.containsKey(pointer)) return;
    _pointers[pointer] = position;
    if (_panPointer == pointer) {
      _updatePan(position, viewport);
      return;
    }
    if (_pointers.length >= 2) {
      _updateTransformGesture(viewport);
      return;
    }
    if (_drawingPointer == pointer && !_suppressDrawingUntilUp) {
      widget.controller.appendPoint(_toCanvasPoint(position));
    }
  }

  void _handlePointerSignal(PointerSignalEvent event, Size viewport) {
    if (event is! PointerScrollEvent || event.scrollDelta.dy == 0) return;
    final factor = event.scrollDelta.dy < 0 ? 1.12 : 1 / 1.12;
    _zoomBy(factor, viewport, focal: event.localPosition);
  }

  void _handlePointerEnd(int pointer) {
    final wasDrawing = _drawingPointer == pointer;
    _pointers.remove(pointer);
    if (wasDrawing) {
      widget.controller.endStroke();
      _drawingPointer = null;
    }
    if (_panPointer == pointer) {
      _panPointer = null;
      _panStartPosition = null;
      _panStartTranslation = null;
    }
    if (_pointers.isEmpty) {
      _suppressDrawingUntilUp = false;
      _gestureContentFocal = null;
    }
  }

  void _beginPan(int pointer, Offset position) {
    _suppressDrawingUntilUp = true;
    _drawingPointer = null;
    widget.controller.endStroke();
    _panPointer = pointer;
    _panStartPosition = position;
    _panStartTranslation = _transform.translation;
  }

  void _updatePan(Offset position, Size viewport) {
    final startPosition = _panStartPosition;
    final startTranslation = _panStartTranslation;
    if (startPosition == null || startTranslation == null) return;
    final translation = startTranslation + position - startPosition;
    setState(() {
      _viewTransform = _transform
          .sync(canvasSize: widget.size, viewportSize: viewport)
          .translatedTo(translation);
    });
  }

  void _startTransformGesture() {
    final focal = _focalPoint();
    _gestureContentFocal = _toCanvasPoint(focal);
    _gestureStartScale = _transform.scale;
    _gestureStartDistance = _pointerDistance().clamp(1.0, double.infinity);
  }

  void _updateTransformGesture(Size viewport) {
    final contentFocal = _gestureContentFocal;
    if (contentFocal == null) {
      _startTransformGesture();
      return;
    }
    final scale =
        (_gestureStartScale *
                (_pointerDistance().clamp(1.0, double.infinity) /
                    _gestureStartDistance))
            .toDouble();
    final focal = _focalPoint();
    setState(() {
      _viewTransform = _transform
          .sync(canvasSize: widget.size, viewportSize: viewport)
          .scaleAround(
            scale: scale,
            viewportFocal: focal,
            contentFocal: contentFocal,
          );
    });
  }

  void _zoomBy(double factor, Size viewport, {Offset? focal}) {
    setState(() {
      final transform = _transform.sync(
        canvasSize: widget.size,
        viewportSize: viewport,
      );
      _viewTransform = transform.zoomBy(
        factor,
        focal: focal ?? Offset(viewport.width / 2, viewport.height / 2),
      );
    });
  }

  NoteCanvasViewTransform _ensureTransform(Size viewport) {
    final existing = _viewTransform;
    final transform = existing == null
        ? NoteCanvasViewTransform.fit(
            canvasSize: widget.size,
            viewportSize: viewport,
          )
        : existing.sync(canvasSize: widget.size, viewportSize: viewport);
    _viewTransform = transform;
    return transform;
  }

  Offset _toCanvasPoint(Offset viewportPoint) {
    return _transform.toCanvasPoint(viewportPoint);
  }

  Offset _focalPoint() {
    var dx = 0.0;
    var dy = 0.0;
    for (final point in _pointers.values) {
      dx += point.dx;
      dy += point.dy;
    }
    return Offset(dx / _pointers.length, dy / _pointers.length);
  }

  double _pointerDistance() {
    if (_pointers.length < 2) return 1;
    final points = _pointers.values.take(2).toList(growable: false);
    return (points[0] - points[1]).distance;
  }

  bool _isDesktopPan(PointerDownEvent event) {
    if (event.kind != PointerDeviceKind.mouse) return false;
    const panButtons = kSecondaryMouseButton | kMiddleMouseButton;
    return (event.buttons & panButtons) != 0;
  }

  NoteCanvasViewTransform get _transform {
    return _viewTransform ??
        NoteCanvasViewTransform.fit(
          canvasSize: widget.size,
          viewportSize: widget.size,
        );
  }
}

class _NoteCanvasSurface extends StatelessWidget {
  const _NoteCanvasSurface({
    required this.controller,
    required this.size,
    required this.backgroundBytes,
    required this.backgroundFit,
  });

  final NoteDrawingController controller;
  final Size size;
  final Uint8List? backgroundBytes;
  final BoxFit backgroundFit;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size.width,
      height: size.height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border.all(
                color: Theme.of(
                  context,
                ).colorScheme.outlineVariant.withValues(alpha: 0.65),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
          ),
          if (backgroundBytes case final bytes?)
            Image.memory(bytes, fit: backgroundFit),
          AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              return CustomPaint(
                painter: NoteStrokePainter(controller.strokes),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _CanvasZoomControls extends StatelessWidget {
  const _CanvasZoomControls({
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onReset,
  });

  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.92),
      elevation: 2,
      borderRadius: BorderRadius.circular(24),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: '缩小',
              onPressed: onZoomOut,
              icon: const Icon(Icons.remove),
              visualDensity: VisualDensity.compact,
            ),
            IconButton(
              tooltip: '适应画布',
              onPressed: onReset,
              icon: const Icon(Icons.fit_screen),
              visualDensity: VisualDensity.compact,
            ),
            IconButton(
              tooltip: '放大',
              onPressed: onZoomIn,
              icon: const Icon(Icons.add),
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }
}
