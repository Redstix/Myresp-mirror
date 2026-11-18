import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/ui/widgets/app_skeleton.dart';

void main() {
  // 注意：Shimmer 内部是无限重复动画，测试只能 pump(duration)，不能
  // pumpAndSettle（否则会因动画永不停止而超时）。
  testWidgets('ThreadListSkeleton renders placeholder rows under a Shimmer', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ThreadListSkeleton(itemCount: 3)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(Shimmer), findsOneWidget);
    expect(find.byType(AppSkeleton), findsWidgets);
  });

  testWidgets('MessageListSkeleton renders bubble placeholders', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: MessageListSkeleton(itemCount: 4)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(Shimmer), findsOneWidget);
    expect(find.byType(AppSkeleton), findsNWidgets(4));
  });
}
