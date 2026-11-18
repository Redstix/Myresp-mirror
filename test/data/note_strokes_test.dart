import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/data/note_strokes.dart';

void main() {
  test('parses flutter note stroke document json', () {
    final document = NoteStrokeDocument.tryParse(
      '{"version":1,"canvasWidth":240,"canvasHeight":320,'
      '"strokes":[{"color":4278190080,"width":4,'
      '"points":[{"x":1,"y":2},{"x":3,"y":4}]}]}',
    );

    expect(document, isNotNull);
    expect(document!.canvasWidth, 240);
    expect(document.canvasHeight, 320);
    expect(document.strokes.single.points.length, 2);
  });

  test('parses XY handwriting stroke format into drawable strokes', () {
    final document = NoteStrokeDocument.tryParse(
      '240,320,20,30&1.0@4.0@1.5=0#-16777216#'
      '1,2,0.5;3,4,0.5#1,2,3,4#4.0',
    );

    expect(document, isNotNull);
    expect(document!.canvasWidth, 240);
    expect(document.canvasHeight, 320);
    expect(document.strokes.single.colorValue, 0xFF000000);
    expect(document.strokes.single.points.length, 2);
  });

  test('preserves XY draw type codes for supported brush styles', () {
    final document = NoteStrokeDocument.tryParse(
      '240,320,20,30&1.0@4.0@1.5='
      '1#-16777216#1,2,0.5;20,30,0.5#1,2,20,30#4.0='
      '2#-16777216#3,4,0.5;30,40,0.5#3,4,30,40#4.0='
      '4#-16777216#5,6,0.5;40,50,0.5#5,6,40,50#4.0='
      '17#-65536#7,8,0.5;50,60,0.5#7,8,50,60#4.0',
    );

    expect(document, isNotNull);
    expect(document!.strokes.map((stroke) => stroke.type), [
      NoteDrawType.line,
      NoteDrawType.dash,
      NoteDrawType.dashLine,
      NoteDrawType.markerCurve,
    ]);
  });

  test('encodes flutter document as XY handwriting stroke format', () {
    final document = NoteStrokeDocument(
      canvasWidth: 240,
      canvasHeight: 320,
      strokes: [
        NoteStroke(
          colorValue: 0xFF000000,
          width: 4,
          drawType: NoteDrawType.line.code,
          points: const [Offset(10, 20), Offset(30, 40)],
        ),
      ],
    );

    final encoded = document.encodeXy();

    expect(NoteStrokeDocument.looksLikeXyFormat(encoded), isTrue);
    expect(encoded, startsWith('240,320,32,42&1.0@4@1.5='));
    expect(encoded, contains('1#-16777216#10,20,0.5;30,40,0.5#'));
    final parsed = NoteStrokeDocument.tryParse(encoded);
    expect(parsed, isNotNull);
    expect(parsed!.strokes.single.type, NoteDrawType.line);
    expect(parsed.strokes.single.colorValue, 0xFF000000);
    expect(parsed.strokes.single.points.length, 2);
  });

  test('scales flutter note document into S6 Lite note canvas profile', () {
    final source = NoteStrokeDocument(
      canvasWidth: 300,
      canvasHeight: 482,
      strokes: [
        NoteStroke(
          colorValue: 0xFF000000,
          width: 4,
          points: const [Offset(30, 48.2), Offset(150, 241)],
        ),
      ],
    );

    final scaled = source.scaledTo(NoteCanvasProfile.canvasSize);

    expect(scaled.canvasWidth, NoteCanvasProfile.canvasWidth);
    expect(scaled.canvasHeight, NoteCanvasProfile.canvasHeight);
    expect(scaled.strokes.single.points.first.dx, closeTo(120, 0.001));
    expect(scaled.strokes.single.points.first.dy, closeTo(192.8, 0.001));
    expect(scaled.strokes.single.points.last.dx, closeTo(600, 0.001));
    expect(scaled.strokes.single.points.last.dy, closeTo(964, 0.001));
  });
}
