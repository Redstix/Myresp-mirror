import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';

import 'app_logger.dart';

class DisplayModeService {
  const DisplayModeService._();

  static Future<void> preferHighRefreshRate() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;

    try {
      await FlutterDisplayMode.setHighRefreshRate();
      final preferred = await FlutterDisplayMode.preferred;
      AppLogger.app('High refresh display mode requested preferred=$preferred');
    } on MissingPluginException catch (error, stackTrace) {
      AppLogger.app(
        'High refresh display mode is unavailable',
        error: error,
        stackTrace: stackTrace,
      );
    } on PlatformException catch (error, stackTrace) {
      AppLogger.app(
        'High refresh display mode request failed: ${error.code}',
        error: error,
        stackTrace: stackTrace,
      );
    } catch (error, stackTrace) {
      AppLogger.app(
        'High refresh display mode request failed',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }
}
