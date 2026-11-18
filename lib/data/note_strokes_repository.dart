import '../core/app_logger.dart';
import 'models.dart';
import 'note_message.dart';
import 'note_strokes.dart';
import 'xy_api_client.dart';

/// 负责笔记笔迹的解析：优先取笔记历史，其次直链 URL，最后回退内联 JSON。
/// 已加载的 URL 会按地址记忆化，避免重复下载。
class NoteStrokesRepository {
  NoteStrokesRepository(this._api);

  final XYApiClient _api;
  final Map<String, Future<NoteStrokeDocument?>> _noteStrokeDocumentsByUrl = {};

  Future<NoteStrokeDocument?> resolveNoteStrokes(
    ChatMessagePayload payload, {
    SessionRef? session,
  }) async {
    final historyDocument = await _resolveNoteHistoryStrokes(
      payload,
      session: session,
    );
    if (historyDocument != null) return historyDocument;

    final directUrl = payload.noteStrokesUrl.trim();
    if (directUrl.isNotEmpty) {
      return _loadNoteStrokesFromUrls([directUrl]);
    }

    return NoteStrokeDocument.tryParse(payload.noteStrokesJson);
  }

  Future<NoteStrokeDocument?> _resolveNoteHistoryStrokes(
    ChatMessagePayload payload, {
    SessionRef? session,
  }) async {
    final noteId = payload.noteId;
    if (noteId <= 0) return null;

    try {
      final histories = await _api.getNoteHistories(
        noteId,
        peerId: payload.noteShared ? '' : session?.id.toString() ?? '',
      );
      final urls = _noteHistoriesForLatestView(histories.histories)
          .map((entry) => entry.url.trim())
          .where((url) => url.isNotEmpty)
          .toList(growable: false);
      if (urls.isEmpty) return null;
      return _loadNoteStrokesFromUrls(urls);
    } catch (error, stackTrace) {
      AppLogger.media(
        'Failed to resolve note history noteId=$noteId',
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  List<NoteHistoryEntry> _noteHistoriesForLatestView(
    List<NoteHistoryEntry> histories,
  ) {
    final sorted = List<NoteHistoryEntry>.of(histories);
    sorted.sort((a, b) {
      final noteOrder = a.noteId.compareTo(b.noteId);
      if (noteOrder != 0) return noteOrder;
      final versionOrder = a.version.compareTo(b.version);
      if (versionOrder != 0) return versionOrder;
      return a.createTime.compareTo(b.createTime);
    });
    return sorted;
  }

  Future<NoteStrokeDocument?> _loadNoteStrokesFromUrls(
    List<String> urls,
  ) async {
    final documents = <NoteStrokeDocument>[];
    for (final url in urls) {
      final document = await _loadNoteStrokeFromUrl(url);
      if (document != null) {
        documents.add(document);
      }
    }
    return NoteStrokeDocument.merge(documents);
  }

  Future<NoteStrokeDocument?> _loadNoteStrokeFromUrl(String url) {
    final cached = _noteStrokeDocumentsByUrl[url];
    if (cached != null) return cached;

    final future = _api
        .downloadText(url)
        .then(NoteStrokeDocument.tryParse)
        .catchError((Object error, StackTrace stackTrace) {
          _noteStrokeDocumentsByUrl.remove(url);
          AppLogger.media(
            'Failed to load note strokes url=$url',
            error: error,
            stackTrace: stackTrace,
          );
          return null;
        });
    _noteStrokeDocumentsByUrl[url] = future;
    return future;
  }
}
