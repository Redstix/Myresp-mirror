import 'dart:convert';

import 'json_utils.dart';

class NoteMessageDraft {
  const NoteMessageDraft({
    required this.previewFileName,
    required this.previewBytes,
    required this.width,
    required this.height,
    required this.strokesJson,
    required this.extendJson,
    this.backgroundFileName = '',
    this.backgroundBytes = const <int>[],
    this.shared = true,
  });

  final String previewFileName;
  final List<int> previewBytes;
  final int width;
  final int height;
  final String strokesJson;
  final String extendJson;
  final String backgroundFileName;
  final List<int> backgroundBytes;
  final bool shared;

  bool get hasStrokes => strokesJson.trim().isNotEmpty;

  bool get hasBackground => backgroundBytes.isNotEmpty;
}

class NoteCreateRequest {
  const NoteCreateRequest({
    required this.sourceId,
    required this.aiChatId,
    required this.url,
    required this.version,
    required this.imageUrl,
    required this.extend,
    required this.sessionType,
    required this.toId,
    required this.isUpdate,
    this.forwardNoteId = -1,
  });

  final int sourceId;
  final int aiChatId;
  final String url;
  final int version;
  final String imageUrl;
  final String extend;
  final String sessionType;
  final String toId;
  final bool isUpdate;
  final int forwardNoteId;

  Map<String, Object?> toJson() {
    return {
      'sourceId': sourceId,
      'aiChatId': aiChatId,
      'url': url,
      'version': version,
      'imageUrl': imageUrl,
      'extend': extend,
      'sessionType': sessionType,
      'toId': toId,
      'isUpdate': isUpdate,
      'aiAnswers': const <Object?>[],
      'forwardNoteId': forwardNoteId,
    };
  }
}

class NoteHistoryResponse {
  const NoteHistoryResponse({required this.histories});

  final List<NoteHistoryEntry> histories;

  factory NoteHistoryResponse.fromJson(Map<String, Object?> json) {
    return NoteHistoryResponse(
      histories: asList(
        json['histories'],
        (item) => NoteHistoryEntry.fromJson(asObject(item)),
      ),
    );
  }
}

class NoteHistoryEntry {
  const NoteHistoryEntry({
    required this.noteId,
    required this.url,
    required this.imageUrl,
    required this.extend,
    required this.version,
    required this.createTime,
    required this.creator,
    required this.sourceId,
    required this.aiChatId,
  });

  final int noteId;
  final String url;
  final String imageUrl;
  final String extend;
  final int version;
  final int createTime;
  final int creator;
  final int sourceId;
  final int aiChatId;

  factory NoteHistoryEntry.fromJson(Map<String, Object?> json) {
    return NoteHistoryEntry(
      noteId: asInt(json['noteId']),
      url: asString(json['url']),
      imageUrl: asString(json['imageUrl']),
      extend: asString(json['extend']),
      version: asInt(json['version']),
      createTime: asInt(json['createTime']),
      creator: asInt(json['creator']),
      sourceId: asInt(json['sourceId']),
      aiChatId: asInt(json['aiChatId']),
    );
  }
}

class NoteCanvasExtend {
  const NoteCanvasExtend({
    required this.density,
    required this.screenWidth,
    required this.screenHeight,
    required this.leftMargin,
    required this.topMargin,
    required this.width,
    required this.height,
  });

  final double density;
  final int screenWidth;
  final int screenHeight;
  final int leftMargin;
  final int topMargin;
  final int width;
  final int height;

  String encode() => jsonEncode({
    'mDensity': density,
    'screenWidth': screenWidth,
    'screenHeight': screenHeight,
    'leftMargin': leftMargin,
    'topMargin': topMargin,
    'width': width,
    'height': height,
  });
}
