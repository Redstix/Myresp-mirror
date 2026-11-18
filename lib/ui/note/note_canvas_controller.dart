import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../data/note_strokes.dart';

class NoteDrawingController extends ChangeNotifier {
  NoteDrawingController({
    Color initialColor = const Color(0xFF111827),
    double initialStrokeWidth = 4,
    NoteDrawType initialDrawType = NoteDrawType.curve,
    NoteStrokeDocument? initialDocument,
  }) : _penColor = initialColor,
       _strokeWidth = initialStrokeWidth,
       _drawType = initialDrawType {
    if (initialDocument != null) {
      _strokes.addAll(initialDocument.strokes);
    }
  }

  final _strokes = <NoteStroke>[];
  NoteStroke? _activeStroke;
  Offset? _strokeStart;
  Color _penColor;
  double _strokeWidth;
  NoteDrawType _drawType;

  List<NoteStroke> get strokes => List.unmodifiable(_strokes);

  Color get penColor => _penColor;

  double get strokeWidth => _strokeWidth;

  NoteDrawType get drawType => _drawType;

  bool get hasContent => _strokes.any((stroke) => stroke.points.isNotEmpty);

  bool get canUndo => _strokes.isNotEmpty;

  void setPenColor(Color color) {
    if (_penColor == color) return;
    _penColor = color;
    notifyListeners();
  }

  void setStrokeWidth(double width) {
    final normalized = width.clamp(1.5, 18.0).toDouble();
    if (_strokeWidth == normalized) return;
    _strokeWidth = normalized;
    notifyListeners();
  }

  void setDrawType(NoteDrawType type) {
    if (_drawType == type) return;
    _drawType = type;
    notifyListeners();
  }

  void startStroke(Offset point) {
    _strokeStart = point;
    final stroke = NoteStroke(
      colorValue: _penColor.toARGB32(),
      width: _strokeWidth,
      points: [point],
      drawType: _drawType.code,
    );
    _activeStroke = stroke;
    _strokes.add(stroke);
    notifyListeners();
  }

  void appendPoint(Offset point) {
    final stroke = _activeStroke;
    if (stroke == null) return;
    if (_isLineLike) {
      final start = _strokeStart ?? stroke.points.first;
      if (stroke.points.length == 1) {
        stroke.points.add(point);
      } else {
        stroke.points
          ..clear()
          ..add(start)
          ..add(point);
      }
      notifyListeners();
      return;
    }
    if (stroke.points.isNotEmpty && (stroke.points.last - point).distance < 1) {
      return;
    }
    stroke.points.add(point);
    notifyListeners();
  }

  void endStroke() {
    _activeStroke = null;
    _strokeStart = null;
  }

  void cancelActiveStroke() {
    final stroke = _activeStroke;
    if (stroke == null) return;
    _strokes.remove(stroke);
    _activeStroke = null;
    _strokeStart = null;
    notifyListeners();
  }

  void undo() {
    if (_strokes.isEmpty) return;
    _strokes.removeLast();
    _activeStroke = null;
    _strokeStart = null;
    notifyListeners();
  }

  void clear() {
    if (_strokes.isEmpty) return;
    _strokes.clear();
    _activeStroke = null;
    _strokeStart = null;
    notifyListeners();
  }

  void replaceDocument(NoteStrokeDocument document) {
    _strokes
      ..clear()
      ..addAll(document.strokes);
    _activeStroke = null;
    _strokeStart = null;
    notifyListeners();
  }

  String encodeDocument({
    required Size canvasSize,
    String backgroundFileName = '',
  }) {
    return toDocument(
      canvasSize: canvasSize,
      backgroundFileName: backgroundFileName,
    ).encode();
  }

  NoteStrokeDocument toDocument({
    required Size canvasSize,
    String backgroundFileName = '',
  }) {
    return NoteStrokeDocument(
      canvasWidth: canvasSize.width,
      canvasHeight: canvasSize.height,
      backgroundFileName: backgroundFileName,
      strokes: List<NoteStroke>.of(_strokes),
    );
  }

  bool get _isLineLike {
    return _drawType == NoteDrawType.line || _drawType == NoteDrawType.dashLine;
  }
}
