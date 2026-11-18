import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart' show ChangeNotifierProvider;

import '../data/chat_backup.dart';
import '../data/local/chat_backup_store.dart';
import '../data/local/app_database.dart';
import '../data/session_store.dart';
import 'chat_backup_controller.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(() => unawaited(database.close()));
  return database;
});

final sessionStoreProvider = Provider<SessionStore>((ref) => SessionStore());

final chatBackupControllerProvider =
    ChangeNotifierProvider<ChatBackupController>((ref) {
      return ChatBackupController(
        service: ChatBackupService(
          store: ChatBackupStore(ref.read(appDatabaseProvider)),
          sessionStore: ref.read(sessionStoreProvider),
        ),
      );
    });
