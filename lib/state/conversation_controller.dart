import 'package:flutter/foundation.dart';

import '../data/models.dart';
import '../data/note_message.dart';
import '../data/note_strokes.dart';
import '../data/read_receipts.dart';
import '../data/upload_progress.dart';
import '../data/video_thumbnail_generator.dart';

enum LoadStatus { idle, loading, refreshing, failed }

class OlderMessagesLoadResult {
  const OlderMessagesLoadResult({
    required this.changed,
    required this.reachedHistoryStart,
  });

  static const none = OlderMessagesLoadResult(
    changed: false,
    reachedHistoryStart: false,
  );

  final bool changed;
  final bool reachedHistoryStart;
}

class ConversationUiStatus {
  const ConversationUiStatus({
    required this.messagesStatus,
    required this.messagesError,
    required this.uploadStatus,
    required this.uploadMessage,
    required this.uploadProgress,
    required this.sendStatus,
    required this.sendError,
    required this.threadSettingsStatus,
    required this.threadSettingsError,
  });

  final LoadStatus messagesStatus;
  final String? messagesError;
  final LoadStatus uploadStatus;
  final String? uploadMessage;
  final UploadProgress? uploadProgress;
  final LoadStatus sendStatus;
  final String? sendError;
  final LoadStatus threadSettingsStatus;
  final String? threadSettingsError;
}

abstract interface class ConversationController implements Listenable {
  int get currentUserId;
  ChatThread? get selectedThread;
  List<ChatThread> get threads;
  List<ChatMessage> get messages;
  int get messagesVersion;
  ConversationUiStatus get conversationStatus;
  Map<int, ContactProfile> get contactDirectory;

  GroupInfo? groupFor(SessionRef session);
  int openedUnreadCountFor(SessionRef session);
  MessageReadReceipt? readReceiptFor(ChatMessage message);

  Future<void> loadLatestMessages({bool quiet = false});

  Future<OlderMessagesLoadResult> loadOlderMessages({
    bool quiet = false,
    int count = 50,
  });

  Future<ChatMessage?> findCachedMessageOnDate({
    required DateTime date,
    Set<ChatMessagePayloadType>? payloadTypes,
  });

  Future<ChatMessage?> findNearestCachedMessageToDate({
    required DateTime date,
    Set<ChatMessagePayloadType>? payloadTypes,
  });

  Future<List<ChatMessage>> searchCachedMessages({
    required String query,
    Set<ChatMessagePayloadType>? payloadTypes,
    int limit = 200,
  });

  Future<bool> sendTextMessage(String content, {String? quote});

  Future<bool> sendImageMessage({
    required String fileName,
    required List<int> bytes,
    required int width,
    required int height,
  });

  Future<bool> sendVideoMessage({
    required String fileName,
    String? path,
    List<int>? bytes,
    required GeneratedVideoThumbnail thumbnail,
  });

  Future<bool> sendNoteMessage({required NoteMessageDraft draft});

  Future<NoteStrokeDocument?> resolveNoteStrokes(
    ChatMessagePayload payload, {
    SessionRef? session,
  });

  Future<bool> revokeMessage(ChatMessage message);

  Future<bool> forwardMessages(
    List<ChatMessage> sourceMessages,
    List<ChatThread> targetThreads,
  );

  Future<bool> setSelectedThreadPinned(bool pinned);

  Future<bool> setSelectedThreadMuted(bool muted);
}
