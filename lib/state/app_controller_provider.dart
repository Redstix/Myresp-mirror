import 'dart:async';

import 'package:flutter_riverpod/legacy.dart';

import 'app_controller.dart';
import 'storage_providers.dart';

final appControllerProvider = ChangeNotifierProvider<AppController>((ref) {
  final controller = AppController(
    sessionStore: ref.read(sessionStoreProvider),
    database: ref.read(appDatabaseProvider),
  );
  unawaited(controller.auth.restoreSession());
  return controller;
});
