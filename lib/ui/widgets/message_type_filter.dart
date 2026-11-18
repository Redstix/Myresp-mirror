import 'package:flutter/material.dart';

import '../../data/models.dart';

enum ChatMessageTypeFilter {
  all(Icons.all_inbox_outlined, '全部', '消息'),
  text(Icons.notes_outlined, '文本', '文本消息'),
  image(Icons.photo_outlined, '图片', '图片消息'),
  video(Icons.movie_outlined, '视频', '视频消息'),
  note(Icons.edit_note_outlined, '笔记', '笔记消息'),
  file(Icons.insert_drive_file_outlined, '文件', '文件消息'),
  audio(Icons.mic_none_outlined, '语音', '语音消息');

  const ChatMessageTypeFilter(this.icon, this.label, this.emptyLabel);

  final IconData icon;
  final String label;
  final String emptyLabel;

  bool accepts(ChatMessage message) {
    final type = message.payload.type;
    return switch (this) {
      ChatMessageTypeFilter.all => true,
      ChatMessageTypeFilter.text => type == ChatMessagePayloadType.text,
      ChatMessageTypeFilter.image => type == ChatMessagePayloadType.image,
      ChatMessageTypeFilter.video => type == ChatMessagePayloadType.video,
      ChatMessageTypeFilter.note => type == ChatMessagePayloadType.note,
      ChatMessageTypeFilter.file => type == ChatMessagePayloadType.file,
      ChatMessageTypeFilter.audio => type == ChatMessagePayloadType.audio,
    };
  }

  List<ChatMessage> filter(List<ChatMessage> messages) {
    if (this == ChatMessageTypeFilter.all) return messages;
    return messages.where(accepts).toList(growable: false);
  }
}
