import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

class AppLogger {
  const AppLogger._();

  static const enabled = bool.fromEnvironment(
    'MY_RESP_LOGS',
    defaultValue: kDebugMode,
  );

  static void realtime(
    String message, {
    Object? error,
    StackTrace? stackTrace,
  }) {
    if (!enabled) return;
    developer.log(
      message,
      name: 'my_resp.realtime',
      error: error,
      stackTrace: stackTrace,
    );
  }

  static void media(String message, {Object? error, StackTrace? stackTrace}) {
    if (!enabled) return;
    developer.log(
      message,
      name: 'my_resp.media',
      error: error,
      stackTrace: stackTrace,
    );
  }

  static void app(String message, {Object? error, StackTrace? stackTrace}) {
    if (!enabled) return;
    developer.log(
      message,
      name: 'my_resp.app',
      error: error,
      stackTrace: stackTrace,
    );
  }
}
