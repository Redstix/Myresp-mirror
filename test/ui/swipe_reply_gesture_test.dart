import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/ui/widgets/swipe_reply_gesture.dart';

void main() {
  testWidgets('ignores mostly vertical drags while scrolling', (tester) async {
    var replies = 0;
    await tester.pumpWidget(
      _Harness(onReply: () => replies++, text: 'scroll message'),
    );

    await tester.drag(find.text('scroll message'), const Offset(42, 120));
    await tester.pumpAndSettle();

    expect(replies, 0);
  });

  testWidgets('still replies for deliberate horizontal swipes', (tester) async {
    var replies = 0;
    await tester.pumpWidget(
      _Harness(onReply: () => replies++, text: 'reply message'),
    );

    await tester.drag(find.text('reply message'), const Offset(82, 12));
    await tester.pumpAndSettle();

    expect(replies, 1);
  });

  testWidgets(
    'starts translating from zero after horizontal intent is locked',
    (tester) async {
      var replies = 0;
      await tester.pumpWidget(
        _Harness(onReply: () => replies++, text: 'smooth message'),
      );

      final gesture = await tester.startGesture(
        tester.getCenter(find.text('smooth message')),
      );
      await gesture.moveBy(const Offset(25, 0));
      await tester.pump();

      expect(_largestHorizontalTranslation(tester), 0);

      await gesture.moveBy(const Offset(8, 0));
      await tester.pump();

      expect(_largestHorizontalTranslation(tester), closeTo(8, 0.01));

      await gesture.up();
      await tester.pumpAndSettle();

      expect(replies, 0);
    },
  );
}

double _largestHorizontalTranslation(WidgetTester tester) {
  final transforms = tester.widgetList<Transform>(find.byType(Transform));
  return transforms
      .map((transform) => transform.transform.storage[12])
      .fold<double>(
        0,
        (largest, value) => value.abs() > largest.abs() ? value : largest,
      );
}

class _Harness extends StatelessWidget {
  const _Harness({required this.onReply, required this.text});

  final VoidCallback onReply;
  final String text;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: SwipeReplyGesture(
            mine: false,
            onReply: onReply,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(text),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
