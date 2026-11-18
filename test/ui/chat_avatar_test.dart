import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/ui/media/cached_image_provider.dart';
import 'package:my_resp/ui/widgets/chat_avatar.dart';

void main() {
  test('normalizes cacheable network image urls', () {
    expect(
      normalizedCacheableImageUrl(' https://example.com/avatar.png '),
      'https://example.com/avatar.png',
    );
    expect(normalizedCacheableImageUrl('http://example.com/a.jpg'), isNotNull);
    expect(normalizedCacheableImageUrl(''), isNull);
    expect(normalizedCacheableImageUrl('/local/avatar.png'), isNull);
    expect(normalizedCacheableImageUrl('ftp://example.com/a.png'), isNull);
  });

  testWidgets('uses cached provider for network avatar urls', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ChatAvatar(
          title: '张三',
          avatarUrl: 'https://example.com/avatar.png',
          isGroup: false,
        ),
      ),
    );

    final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    expect(avatar.backgroundImage, isA<CachedNetworkImageProvider>());
    expect(find.text('张'), findsNothing);
  });

  testWidgets('falls back to initial for non-network avatar urls', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: ChatAvatar(
          title: '张三',
          avatarUrl: '/storage/avatar.png',
          isGroup: false,
        ),
      ),
    );

    final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    expect(avatar.backgroundImage, isNull);
    expect(find.text('张'), findsOneWidget);
  });
}
