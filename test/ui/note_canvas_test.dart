import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/data/note_strokes.dart';
import 'package:my_resp/ui/note/note_canvas.dart';
import 'package:my_resp/ui/note/note_canvas_controller.dart';
import 'package:my_resp/ui/note/note_canvas_view_transform.dart';
import 'package:my_resp/ui/note/note_editor_route.dart';

void main() {
  test('note canvas zoom out clamps to the fitted scale', () {
    final fit = NoteCanvasViewTransform.fit(
      canvasSize: const Size(1000, 2000),
      viewportSize: const Size(400, 400),
    );
    final focal = const Offset(200, 200);
    final slightlyZoomed = fit.scaleAround(
      scale: fit.fitScale * 1.1,
      viewportFocal: focal,
      contentFocal: fit.toCanvasPoint(focal),
    );

    final snappedToFit = slightlyZoomed.zoomBy(0.8, focal: focal);
    final stillFit = snappedToFit.zoomBy(0.8, focal: focal);

    expect(fit.fitScale, closeTo(0.2, 0.0001));
    expect(fit.scale, closeTo(fit.fitScale, 0.0001));
    expect(slightlyZoomed.scale, closeTo(fit.fitScale * 1.1, 0.0001));
    expect(snappedToFit.scale, closeTo(fit.fitScale, 0.0001));
    expect(stillFit.scale, closeTo(fit.fitScale, 0.0001));
  });

  testWidgets('note canvas draws in canvas coordinates after zooming', (
    tester,
  ) async {
    final controller = NoteDrawingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            height: 300,
            child: NoteCanvas(
              controller: controller,
              size: const Size(100, 200),
            ),
          ),
        ),
      ),
    );

    await tester.dragFrom(const Offset(150, 150), const Offset(0, 40));
    await tester.pump();

    expect(controller.strokes, hasLength(1));
    expect(controller.strokes.single.points.first.dx, closeTo(50, 0.001));
    expect(controller.strokes.single.points.first.dy, closeTo(100, 0.001));
    expect(controller.strokes.single.points.last.dx, closeTo(50, 0.001));
    expect(controller.strokes.single.points.last.dy, closeTo(126.667, 0.001));

    controller.clear();

    await tester.tap(find.byTooltip('放大'));
    await tester.pumpAndSettle();
    await tester.dragFrom(const Offset(150, 150), const Offset(30, 0));
    await tester.pump();

    expect(controller.strokes, hasLength(1));
    expect(controller.strokes.single.points.first.dx, closeTo(50, 0.001));
    expect(controller.strokes.single.points.first.dy, closeTo(100, 0.001));
    expect(controller.strokes.single.points.last.dx, closeTo(66, 0.001));
    expect(controller.strokes.single.points.last.dy, closeTo(100, 0.001));
  });

  testWidgets('note editor keeps the XY compatible canvas size', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1169, 768);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: NoteEditorRoute()));

    final canvas = tester.widget<NoteCanvas>(find.byType(NoteCanvas));
    final canvasBox = tester.renderObject<RenderBox>(find.byType(NoteCanvas));
    final paintedCanvasBox = tester.renderObject<RenderBox>(
      find
          .descendant(
            of: find.byType(NoteCanvas),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );

    expect(canvas.size, NoteCanvasProfile.canvasSize);
    expect(canvasBox.size.height, greaterThan(500));
    expect(paintedCanvasBox.size.height, NoteCanvasProfile.canvasHeight);
  });
}
