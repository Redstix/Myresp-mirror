import 'package:flutter/material.dart';

import '../../data/models.dart';

class MessageQuotePreview extends StatelessWidget {
  const MessageQuotePreview({
    super.key,
    required this.quote,
    required this.currentUserId,
    required this.contactDirectory,
    required this.foreground,
    this.onTap,
  });

  final ChatMessageQuote quote;
  final int currentUserId;
  final Map<int, ContactProfile> contactDirectory;
  final Color foreground;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final preview = Container(
      key: ValueKey('quote-preview-${quote.msgId}'),
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.fromLTRB(9, 6, 9, 6),
      decoration: BoxDecoration(
        color: foreground.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border(left: BorderSide(color: scheme.primary, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _authorLabel(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            _contentLabel(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: foreground.withValues(alpha: 0.72),
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return preview;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: Semantics(
        button: true,
        label: '定位引用消息',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: preview,
        ),
      ),
    );
  }

  String _authorLabel() {
    final id = int.tryParse(quote.fromId.trim()) ?? 0;
    if (id > 0 && id == currentUserId) return '我';
    final name = contactDirectory[id]?.displayName.trim();
    if (name != null && name.isNotEmpty) return name;
    return quote.fromId.trim().isEmpty ? '原消息' : quote.fromId.trim();
  }

  String _contentLabel() {
    final payload = quote.payload;
    final text = switch (payload.type) {
      ChatMessagePayloadType.image => '[图片]',
      ChatMessagePayloadType.video => '[视频]',
      ChatMessagePayloadType.note => '[笔记]',
      ChatMessagePayloadType.file =>
        payload.text.isEmpty ? '[文件]' : payload.text,
      ChatMessagePayloadType.empty => '[空消息]',
      _ => payload.text,
    };
    final trimmed = text.trim();
    return trimmed.isEmpty ? '[消息]' : trimmed;
  }
}
