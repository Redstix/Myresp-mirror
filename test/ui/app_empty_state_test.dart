import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/ui/widgets/app_empty_state.dart';

void main() {
  testWidgets('renders icon, title, subtitle and optional action', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppEmptyState(
            icon: Icons.inbox_outlined,
            title: '暂无内容',
            subtitle: '稍后再来看看',
            action: FilledButton(onPressed: () {}, child: const Text('刷新')),
          ),
        ),
      ),
    );

    expect(find.text('暂无内容'), findsOneWidget);
    expect(find.text('稍后再来看看'), findsOneWidget);
    expect(find.text('刷新'), findsOneWidget);
    expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
  });

  testWidgets('omits subtitle and action when not provided', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AppEmptyState(icon: Icons.search_off, title: '没有结果'),
        ),
      ),
    );

    expect(find.text('没有结果'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });
}
