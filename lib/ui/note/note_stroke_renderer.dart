import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/note_strokes.dart';

class NoteStrokeRenderer {
  const NoteStrokeRenderer();

  void paint(Canvas canvas, Iterable<NoteStroke> strokes) {
    for (final stroke in strokes) {
      paintStroke(canvas, stroke);
    }
  }

  void paintStroke(Canvas canvas, NoteStroke stroke) {
    if (stroke.points.isEmpty) return;

    final paint = _paintFor(stroke);
    if (stroke.points.length == 1) {
      canvas.drawCircle(
        stroke.points.single,
        math.max(1, stroke.width / 2),
        paint..style = PaintingStyle.fill,
      );
      return;
    }

    final type = stroke.type;
    if (type == NoteDrawType.line || type == NoteDrawType.dashLine) {
      _drawLine(canvas, stroke, paint, dashed: type == NoteDrawType.dashLine);
      return;
    }

    final path = _curvePath(stroke.points);
    if (type == NoteDrawType.dash) {
      _drawDashedPath(canvas, path, paint, stroke.width);
      return;
    }

    canvas.drawPath(path, paint);
  }

  Paint _paintFor(NoteStroke stroke) {
    var color = Color(stroke.colorValue);
    if (stroke.type == NoteDrawType.markerCurve) {
      color = color.withValues(alpha: math.min(color.a, 0.30));
    }
    return Paint()
      ..color = color
      ..strokeWidth = stroke.width
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
  }

  void _drawLine(
    Canvas canvas,
    NoteStroke stroke,
    Paint paint, {
    required bool dashed,
  }) {
    final start = stroke.points.first;
    final end = stroke.points.last;
    if (!dashed) {
      canvas.drawLine(start, end, paint);
      return;
    }
    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..lineTo(end.dx, end.dy);
    _drawDashedPath(canvas, path, paint, stroke.width);
  }

  Path _curvePath(List<Offset> points) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var index = 1; index < points.length; index += 1) {
      final previous = points[index - 1];
      final current = points[index];
      final mid = Offset(
        (previous.dx + current.dx) / 2,
        (previous.dy + current.dy) / 2,
      );
      path.quadraticBezierTo(previous.dx, previous.dy, mid.dx, mid.dy);
    }
    path.lineTo(points.last.dx, points.last.dy);
    return path;
  }

  void _drawDashedPath(Canvas canvas, Path path, Paint paint, double width) {
    final dash = math.max(6.0, width * 2.4);
    final gap = math.max(4.0, width * 1.6);
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = math.min(distance + dash, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance = next + gap;
      }
    }
  }
}
