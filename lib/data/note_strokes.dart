import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'json_utils.dart';

class NoteCanvasProfile {
  const NoteCanvasProfile._();

  // XY NOTE was designed around Samsung Tab S6 Lite portrait:
  // physical screen 1200x2000, note content area screenshot 1200x1928.
  static const screenWidth = 1200;
  static const screenHeight = 2000;
  static const canvasWidth = 1200.0;
  static const canvasHeight = 1928.0;
  static const adaptationDensity = 1.5;
  static const canvasSize = Size(canvasWidth, canvasHeight);
}

enum NoteDrawType {
  curve(0),
  line(1),
  dash(2),
  dashLine(4),
  markerCurve(17);

  const NoteDrawType(this.code);

  final int code;

  static NoteDrawType fromCode(int code) {
    for (final type in values) {
      if (type.code == code) return type;
    }
    return curve;
  }
}

class NoteStroke {
  NoteStroke({
    required this.colorValue,
    required this.width,
    required Iterable<Offset> points,
    this.drawType = 0,
  }) : points = List<Offset>.of(points);

  final int colorValue;
  final double width;
  final int drawType;
  final List<Offset> points;

  NoteDrawType get type => NoteDrawType.fromCode(drawType);

  Map<String, Object?> toJson() {
    return {
      'color': colorValue,
      'width': width,
      'drawType': drawType,
      'points': [
        for (final point in points) {'x': point.dx, 'y': point.dy},
      ],
    };
  }
}

class NoteStrokeDocument {
  const NoteStrokeDocument({
    required this.canvasWidth,
    required this.canvasHeight,
    required this.strokes,
    this.backgroundFileName = '',
  });

  final double canvasWidth;
  final double canvasHeight;
  final String backgroundFileName;
  final List<NoteStroke> strokes;

  bool get hasContent => strokes.any((stroke) => stroke.points.isNotEmpty);

  Size get canvasSize {
    if (canvasWidth <= 0 || canvasHeight <= 0) return Size.zero;
    return Size(canvasWidth, canvasHeight);
  }

  String encode() => jsonEncode({
    'version': 1,
    'canvasWidth': canvasWidth,
    'canvasHeight': canvasHeight,
    'backgroundFileName': backgroundFileName,
    'strokes': [for (final stroke in strokes) stroke.toJson()],
  });

  String encodeXy({
    double strokeDensity = NoteCanvasProfile.adaptationDensity,
  }) {
    final drawableStrokes = strokes
        .where((stroke) => stroke.points.isNotEmpty)
        .toList(growable: false);
    if (drawableStrokes.isEmpty) return '';

    final pathTexts = <String>[];
    var strokeRight = 0.0;
    var strokeBottom = 0.0;

    for (final stroke in drawableStrokes) {
      final points = stroke.points;
      final paintSizeThreshold = _paintSizeThresholdFor(stroke.width);
      final expand = math.max(1.0, stroke.width / 2);
      var left = points.first.dx;
      var top = points.first.dy;
      var right = points.first.dx;
      var bottom = points.first.dy;
      for (final point in points.skip(1)) {
        left = math.min(left, point.dx);
        top = math.min(top, point.dy);
        right = math.max(right, point.dx);
        bottom = math.max(bottom, point.dy);
      }
      left = math.max(0.0, left - expand);
      top = math.max(0.0, top - expand);
      right += expand;
      bottom += expand;
      strokeRight = math.max(strokeRight, right);
      strokeBottom = math.max(strokeBottom, bottom);

      final pointText = points
          .map(
            (point) =>
                '${_formatStrokeNumber(point.dx)},'
                '${_formatStrokeNumber(point.dy)},0.5',
          )
          .join(_xyPointsSeparator);
      pathTexts.add(
        [
          stroke.drawType,
          _toSignedInt32(stroke.colorValue),
          pointText,
          [
            _formatStrokeNumber(left),
            _formatStrokeNumber(top),
            _formatStrokeNumber(right),
            _formatStrokeNumber(bottom),
          ].join(_xyPointSeparator),
          _formatStrokeNumber(paintSizeThreshold),
        ].join(_xyPathInnerSeparator),
      );
    }

    final width = math.max(canvasWidth, strokeRight).ceil();
    final height = math.max(canvasHeight, strokeBottom).ceil();
    final strokeWidth = strokeRight.ceil();
    final strokeHeight = strokeBottom.ceil();
    final header =
        '$width,$height,$strokeWidth,$strokeHeight'
        '$_xyHeaderSeparator'
        '1.0$_xyHeaderAttrSeparator'
        '${_formatStrokeNumber(_defaultPaintSizeThreshold)}'
        '$_xyHeaderAttrSeparator${_formatStrokeNumber(strokeDensity)}';
    return '$header$_xyPathSeparator${pathTexts.join(_xyPathSeparator)}';
  }

  NoteStrokeDocument scaledTo(Size targetSize) {
    if (targetSize.width <= 0 || targetSize.height <= 0) return this;
    final sourceSize = canvasSize;
    if (sourceSize.width <= 0 || sourceSize.height <= 0) {
      return NoteStrokeDocument(
        canvasWidth: targetSize.width,
        canvasHeight: targetSize.height,
        backgroundFileName: backgroundFileName,
        strokes: strokes,
      );
    }
    final scaleX = targetSize.width / sourceSize.width;
    final scaleY = targetSize.height / sourceSize.height;
    if ((scaleX - 1).abs() < 0.0001 && (scaleY - 1).abs() < 0.0001) {
      return this;
    }
    return NoteStrokeDocument(
      canvasWidth: targetSize.width,
      canvasHeight: targetSize.height,
      backgroundFileName: backgroundFileName,
      strokes: [
        for (final stroke in strokes)
          NoteStroke(
            colorValue: stroke.colorValue,
            width: stroke.width,
            drawType: stroke.drawType,
            points: [
              for (final point in stroke.points)
                Offset(point.dx * scaleX, point.dy * scaleY),
            ],
          ),
      ],
    );
  }

  static NoteStrokeDocument? merge(Iterable<NoteStrokeDocument> documents) {
    final strokes = <NoteStroke>[];
    var width = 0.0;
    var height = 0.0;
    var backgroundFileName = '';
    for (final document in documents) {
      if (!document.hasContent) continue;
      strokes.addAll(document.strokes);
      width = width < document.canvasWidth ? document.canvasWidth : width;
      height = height < document.canvasHeight ? document.canvasHeight : height;
      if (backgroundFileName.isEmpty) {
        backgroundFileName = document.backgroundFileName;
      }
    }
    if (strokes.isEmpty) return null;
    return NoteStrokeDocument(
      canvasWidth: width,
      canvasHeight: height,
      backgroundFileName: backgroundFileName,
      strokes: strokes,
    );
  }

  static NoteStrokeDocument? tryParse(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    return _parseJsonDocument(trimmed) ?? _parseXyStrokeDocument(trimmed);
  }

  static bool looksLikeXyFormat(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty || trimmed.startsWith('{') || trimmed.startsWith('[')) {
      return false;
    }
    return _strokePathsIndex(trimmed) >= 0;
  }

  static NoteStrokeDocument? _parseJsonDocument(String text) {
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map) return null;
      final object = asObject(decoded);
      final strokes = asList(object['strokes'], (item) {
        final stroke = asObject(item);
        final points = asList(stroke['points'], (pointItem) {
          final point = asObject(pointItem);
          return Offset(_asDouble(point['x']), _asDouble(point['y']));
        }).where((point) => point.dx.isFinite && point.dy.isFinite);
        return NoteStroke(
          colorValue: asInt(stroke['color'], fallback: 0xFF111827),
          width: _asDouble(stroke['width'], fallback: 4),
          drawType: asInt(stroke['drawType']),
          points: points,
        );
      }).where((stroke) => stroke.points.isNotEmpty).toList(growable: false);
      if (strokes.isEmpty) return null;
      return NoteStrokeDocument(
        canvasWidth: _asDouble(object['canvasWidth']),
        canvasHeight: _asDouble(object['canvasHeight']),
        backgroundFileName: asString(object['backgroundFileName']),
        strokes: strokes,
      );
    } catch (_) {
      return null;
    }
  }

  static NoteStrokeDocument? _parseXyStrokeDocument(String text) {
    final headerEnd = text.indexOf(_xyHeaderSeparator);
    if (headerEnd <= 0) return null;
    final pathStart = _strokePathsIndex(text);
    if (pathStart < 0 || pathStart + 1 >= text.length) return null;

    final headerValues = text.substring(0, headerEnd).split(_xyPointSeparator);
    if (headerValues.length < 2) return null;
    final width = _parseDouble(headerValues[0]);
    final height = _parseDouble(headerValues[1]);
    final density = _parseXyStrokeDensity(text);
    final scale = density > 0
        ? NoteCanvasProfile.adaptationDensity / density
        : 1.0;
    final defaultWidth = _parseXyHeaderPaintThreshold(text);

    final strokes = <NoteStroke>[];
    for (final rawPath
        in text.substring(pathStart + 1).split(_xyPathSeparator)) {
      final path = rawPath.trim();
      if (path.length <= 1) continue;
      final parts = path.split(_xyPathInnerSeparator);
      if (parts.length < 3) continue;
      final points = _parseXyPoints(parts[2], scale);
      if (points.isEmpty) continue;
      final threshold = parts.length > 4
          ? _parseDouble(parts[4], fallback: defaultWidth)
          : defaultWidth;
      final paintWidth = threshold > 0 ? 1 + (threshold * 0.5 * scale) : 4.0;
      strokes.add(
        NoteStroke(
          colorValue: _normalizeColor(asInt(parts[1], fallback: 0xFF111827)),
          width: paintWidth.clamp(1.5, 28.0).toDouble(),
          drawType: asInt(parts[0]),
          points: points,
        ),
      );
    }
    if (strokes.isEmpty) return null;
    return NoteStrokeDocument(
      canvasWidth: width > 0 ? width * scale : 0,
      canvasHeight: height > 0 ? height * scale : 0,
      strokes: strokes,
    );
  }

  static int _strokePathsIndex(String stroke) {
    final lastAttr = stroke.lastIndexOf(_xyHeaderAttrSeparator);
    final firstInner = stroke.indexOf(_xyPathInnerSeparator);
    if (lastAttr < 0 || firstInner < 0 || lastAttr >= firstInner) return -1;
    final between = stroke.substring(lastAttr + 1, firstInner);
    if (between.contains(_xyPathSeparator)) {
      return stroke.indexOf(_xyPathSeparator);
    }
    return lastAttr;
  }

  static double _parseXyStrokeDensity(String text) {
    try {
      final start = text.lastIndexOf(_xyHeaderAttrSeparator);
      final end = text.indexOf(_xyPathSeparator);
      if (start < 0 || end <= start) return 1;
      return _parseDouble(text.substring(start + 1, end), fallback: 1);
    } catch (_) {
      return 1;
    }
  }

  static double _parseXyHeaderPaintThreshold(String text) {
    final pathStart = _strokePathsIndex(text);
    if (pathStart <= 0) return 4;
    final header = text.substring(0, pathStart);
    final attrsStart = header.indexOf(_xyHeaderSeparator);
    if (attrsStart < 0) return 4;
    final attrs = header
        .substring(attrsStart + 1)
        .split(_xyHeaderAttrSeparator);
    if (attrs.length < 2) return 4;
    return _parseDouble(attrs[1], fallback: 4);
  }

  static List<Offset> _parseXyPoints(String text, double scale) {
    final points = <Offset>[];
    for (final rawPoint in text.split(_xyPointsSeparator)) {
      if (rawPoint.trim().isEmpty) continue;
      final values = rawPoint.split(_xyPointSeparator);
      if (values.length < 2) continue;
      final x = _parseDouble(values[0]) * scale;
      final y = _parseDouble(values[1]) * scale;
      if (x.isFinite && y.isFinite) {
        points.add(Offset(x, y));
      }
    }
    return points;
  }

  static int _normalizeColor(int value) {
    if (value < 0) return value.toUnsigned(32);
    if (value <= 0x00FFFFFF) return 0xFF000000 | value;
    return value;
  }

  static double _asDouble(Object? value, {double fallback = 0}) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? fallback;
    return fallback;
  }

  static double _parseDouble(String value, {double fallback = 0}) {
    return double.tryParse(value.trim()) ?? fallback;
  }

  static double _paintSizeThresholdFor(double strokeWidth) {
    if (!strokeWidth.isFinite || strokeWidth <= 0) {
      return _defaultPaintSizeThreshold;
    }
    return math.max(1.0, (strokeWidth - 1.0) * 2.0);
  }

  static String _formatStrokeNumber(num value) {
    if (!value.isFinite) return '0';
    final rounded = (value * 100).round() / 100;
    if (rounded == rounded.roundToDouble()) {
      return rounded.round().toString();
    }
    var text = rounded.toStringAsFixed(2);
    while (text.contains('.') && text.endsWith('0')) {
      text = text.substring(0, text.length - 1);
    }
    if (text.endsWith('.')) {
      text = text.substring(0, text.length - 1);
    }
    return text;
  }

  static int _toSignedInt32(int value) {
    final normalized = value.toUnsigned(32);
    if (normalized >= 0x80000000) {
      return normalized - 0x100000000;
    }
    return normalized;
  }
}

const _defaultPaintSizeThreshold = 4.0;
const _xyHeaderSeparator = '&';
const _xyHeaderAttrSeparator = '@';
const _xyPathSeparator = '=';
const _xyPathInnerSeparator = '#';
const _xyPointSeparator = ',';
const _xyPointsSeparator = ';';
