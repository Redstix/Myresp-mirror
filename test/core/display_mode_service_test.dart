import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_resp/core/display_mode_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('flutter_display_mode');

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test(
    'requests highest refresh rate for the active Android resolution',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final calls = <MethodCall>[];

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call);
            return switch (call.method) {
              'getSupportedModes' => [
                {'id': 1, 'width': 1080, 'height': 2400, 'refreshRate': 60.0},
                {'id': 2, 'width': 1080, 'height': 2400, 'refreshRate': 120.0},
                {'id': 3, 'width': 720, 'height': 1600, 'refreshRate': 144.0},
              ],
              'getActiveMode' => {
                'id': 1,
                'width': 1080,
                'height': 2400,
                'refreshRate': 60.0,
              },
              'setPreferredMode' => null,
              'getPreferredMode' => {
                'id': 2,
                'width': 1080,
                'height': 2400,
                'refreshRate': 120.0,
              },
              _ => fail('Unexpected method ${call.method}'),
            };
          });

      await DisplayModeService.preferHighRefreshRate();

      expect(calls.map((call) => call.method), [
        'getSupportedModes',
        'getActiveMode',
        'setPreferredMode',
        'getPreferredMode',
      ]);
      expect(calls[2].arguments, {'mode': 2});
    },
  );

  test('does not call display mode plugin outside Android', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    var called = false;

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          called = true;
          return null;
        });

    await DisplayModeService.preferHighRefreshRate();

    expect(called, isFalse);
  });
}
