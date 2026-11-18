import 'package:flutter/material.dart';

import '../../data/note_strokes.dart';
import 'note_stroke_renderer.dart';

class NoteStrokePainter extends CustomPainter {
  const NoteStrokePainter(this.strokes);

  static const _renderer = NoteStrokeRenderer();

  final List<NoteStroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    _renderer.paint(canvas, strokes);
  }

  @override
  bool shouldRepaint(covariant NoteStrokePainter oldDelegate) {
    return oldDelegate.strokes != strokes;
  }
}
