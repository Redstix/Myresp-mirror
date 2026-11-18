import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/ui/media/image_gallery_preview.dart';
import 'package:my_resp/ui/media/image_preview_item.dart';
import 'package:my_resp/ui/media/image_save_service.dart';

void main() {
  testWidgets('image preview navigates with desktop buttons', (tester) async {
    await _pumpPreview(
      tester,
      items: const [
        ImagePreviewItem(id: 'a', url: 'https://files.example.test/a.png'),
        ImagePreviewItem(id: 'b', url: 'https://files.example.test/b.png'),
      ],
    );

    expect(find.text('1/2'), findsOneWidget);
    expect(find.byTooltip('更多操作'), findsOneWidget);
    expect(find.byTooltip('上一张图片'), findsOneWidget);
    expect(find.byTooltip('下一张图片'), findsOneWidget);

    await tester.tap(find.byTooltip('下一张图片'));
    await tester.pump(const Duration(milliseconds: 240));

    expect(find.text('2/2'), findsOneWidget);

    await tester.tap(find.byTooltip('上一张图片'));
    await tester.pump(const Duration(milliseconds: 240));

    expect(find.text('1/2'), findsOneWidget);
  });

  testWidgets('image preview copies current image link', (tester) async {
    final copiedTexts = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            final data = call.arguments as Map<Object?, Object?>;
            copiedTexts.add(data['text']! as String);
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await _pumpPreview(
      tester,
      items: const [
        ImagePreviewItem(id: 'a', url: 'https://files.example.test/a.png'),
        ImagePreviewItem(id: 'b', url: 'https://files.example.test/b.png'),
      ],
      initialIndex: 1,
    );

    await _tapPreviewMenuItem(tester, '复制图片链接');

    expect(copiedTexts, ['https://files.example.test/b.png']);
    expect(find.text('已复制图片链接'), findsOneWidget);
  });

  testWidgets('image preview saves current image through service', (
    tester,
  ) async {
    final saveService = _FakeImageSaveService(
      result: const ImageSaveResult.gallery(),
    );

    await _pumpPreview(
      tester,
      items: const [
        ImagePreviewItem(id: 'a', url: 'https://files.example.test/a.png'),
        ImagePreviewItem(id: 'b', url: 'https://files.example.test/b.png'),
      ],
      initialIndex: 1,
      saveService: saveService,
    );

    await _tapPreviewMenuItem(tester, '保存图片');
    await tester.pump();
    await tester.pump();

    expect(saveService.savedUrls, ['https://files.example.test/b.png']);
    expect(find.text('已保存到相册'), findsOneWidget);
  });

  testWidgets('image preview chrome auto hides after idle delay', (
    tester,
  ) async {
    await _pumpPreview(
      tester,
      items: const [
        ImagePreviewItem(id: 'a', url: 'https://files.example.test/a.png'),
      ],
    );

    expect(_chromeOpacity(tester), 1);

    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 220));

    expect(_chromeOpacity(tester), 0);
  });
}

Future<void> _pumpPreview(
  WidgetTester tester, {
  required List<ImagePreviewItem> items,
  int initialIndex = 0,
  ImageSaveService? saveService,
}) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ImageGalleryPreviewDialog(
          items: items,
          initialIndex: initialIndex,
          saveService: saveService ?? _FakeImageSaveService(),
        ),
      ),
    ),
  );
}

Future<void> _tapPreviewMenuItem(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('更多操作'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
  expect(find.byKey(_previewMenuItemKey(label)), findsOneWidget);
  await tester.tap(find.text(label).last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 350));
}

Key _previewMenuItemKey(String label) {
  return switch (label) {
    '保存图片' => const ValueKey('image-preview-save-action'),
    '复制图片链接' => const ValueKey('image-preview-copy-action'),
    _ => ValueKey('image-preview-action-$label'),
  };
}

double _chromeOpacity(WidgetTester tester) {
  final opacity = tester.widget<AnimatedOpacity>(
    find.byKey(const ValueKey('image-preview-chrome-opacity')),
  );
  return opacity.opacity;
}

class _FakeImageSaveService extends ImageSaveService {
  _FakeImageSaveService({
    this.result = const ImageSaveResult.file('/tmp/a.png'),
  });

  final ImageSaveResult result;
  final savedUrls = <String>[];

  @override
  Future<ImageSaveResult> saveNetworkImage(String url) async {
    savedUrls.add(url);
    return result;
  }
}
