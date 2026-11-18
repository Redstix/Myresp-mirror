import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/models.dart';
import '../../data/note_message.dart';
import '../../data/read_receipts.dart';
import '../media/image_preview_item.dart';
import '../media/note_message_preview.dart';
import '../media/voice_message_player.dart';
import '../theme/app_dimens.dart';
import '../theme/app_palette.dart';
import '../util/app_feedback.dart';
import '../util/app_time.dart';
import 'chat_avatar.dart';
import 'chat_message_display_data.dart';
import 'message_actions.dart';
import 'message_meta.dart';
import 'message_payload_view.dart';
import 'message_quote_preview.dart';
import 'swipe_reply_gesture.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    required this.currentUserId,
    this.senderName,
    this.senderAvatarUrl = '',
    this.showSenderName = false,
    this.showSenderAvatar = false,
    this.reserveSenderAvatar = false,
    this.clusterPosition = MessageClusterPosition.single,
    this.contactDirectory = const {},
    this.imagePreviewItems = const [],
    this.imagePreviewId,
    this.readReceipt,
    this.onReadReceiptTap,
    this.highlighted = false,
    this.onReply,
    this.onForward,
    this.onRevoke,
    this.onQuoteTap,
    this.voicePlayer,
    this.noteStrokeLoader,
    this.onNoteDraftReady,
  });

  final ChatMessage message;
  final int currentUserId;
  final String? senderName;
  final String senderAvatarUrl;
  final bool showSenderName;
  final bool showSenderAvatar;
  final bool reserveSenderAvatar;
  final MessageClusterPosition clusterPosition;
  final Map<int, ContactProfile> contactDirectory;
  final List<ImagePreviewItem> imagePreviewItems;
  final String? imagePreviewId;
  final MessageReadReceipt? readReceipt;
  final ValueChanged<MessageReadReceipt>? onReadReceiptTap;
  final bool highlighted;
  final ValueChanged<ChatMessage>? onReply;
  final ValueChanged<ChatMessage>? onForward;
  final ValueChanged<ChatMessage>? onRevoke;
  final ValueChanged<ChatMessageQuote>? onQuoteTap;
  final VoiceMessagePlayer? voicePlayer;
  final NoteStrokeLoader? noteStrokeLoader;
  final Future<bool> Function(NoteMessageDraft draft)? onNoteDraftReady;

  @override
  Widget build(BuildContext context) {
    final mine = message.isMine(currentUserId);
    if (message.isRevoked) {
      return _RevokedMessageNotice(text: _revokeText(mine));
    }

    final payload = message.payload;
    final showAuthor = showSenderName && !mine && clusterPosition.startsCluster;
    final scheme = Theme.of(context).colorScheme;
    final palette = context.palette;
    final background = mine ? palette.outgoingBubble : palette.incomingBubble;
    final foreground = mine
        ? palette.onOutgoingBubble
        : palette.onIncomingBubble;
    final bubbleBackground = highlighted
        ? Color.alphaBlend(
            palette.messageHighlight.withValues(alpha: mine ? 0.5 : 0.62),
            background,
          )
        : background;
    final bubbleBorder = highlighted
        ? Border.all(color: scheme.tertiary.withValues(alpha: 0.9), width: 2)
        : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final reserve = constraints.maxWidth < 520 ? 52.0 : 88.0;
        final avatarSlot = !mine && reserveSenderAvatar ? 38.0 : 0.0;
        final avatarGap = avatarSlot > 0 ? 6.0 : 0.0;
        final left = mine ? reserve : AppSpacing.md;
        final right = mine ? AppSpacing.md : reserve;
        final available =
            (constraints.maxWidth - left - right - avatarSlot - avatarGap)
                .clamp(160.0, 560.0);
        // 聚类节奏：簇首留更大上间距、簇尾留小下间距，簇内仅 1px，
        // 让连续消息成组、组间有呼吸感。
        final topPad = clusterPosition.startsCluster ? AppSpacing.sm : 1.0;
        final bottomPad = clusterPosition.endsCluster ? AppSpacing.xxs : 1.0;
        final copyTarget = _copyTarget(payload);
        final replyAction = onReply == null ? null : () => onReply!(message);
        final forwardAction = onForward == null
            ? null
            : () => onForward!(message);
        final revokeAction = _canRevoke(mine) ? () => onRevoke!(message) : null;
        final horizontalContentPadding = _isTightMedia(payload) ? 8.0 : 24.0;
        final bodyMaxWidth = math.max(
          1.0,
          available - horizontalContentPadding,
        );
        final bubble = Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (event) {
            if (event.buttons == kSecondaryMouseButton) {
              _showMessageMenu(context, event.position, payload);
            }
          },
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onLongPressStart: (details) =>
                _showMessageMenu(context, details.globalPosition, payload),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: available),
              child: _BubbleWidthBox(
                shrinkWrap: true,
                child: AnimatedContainer(
                  duration: AppDurations.normal,
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    color: bubbleBackground,
                    borderRadius: _bubbleRadius(mine),
                    border: bubbleBorder,
                    boxShadow: [
                      BoxShadow(
                        color: palette.bubbleShadow,
                        blurRadius: 1.5,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: _isTightMedia(payload)
                        ? const EdgeInsets.all(AppSpacing.xs)
                        : const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            AppSpacing.sm,
                            AppSpacing.md,
                            AppSpacing.sm,
                          ),
                    child: DefaultTextStyle(
                      style: TextStyle(color: foreground),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (showAuthor)
                            _SenderName(
                              name: _senderLabel(),
                              foreground: foreground,
                            ),
                          if (_showKindHint(payload))
                            _KindHint(message: message, foreground: foreground),
                          if (message.quotedMessage case final quote?)
                            MessageQuotePreview(
                              quote: quote,
                              currentUserId: currentUserId,
                              contactDirectory: contactDirectory,
                              foreground: foreground,
                              onTap: quote.msgId <= 0 || onQuoteTap == null
                                  ? null
                                  : () => onQuoteTap!(quote),
                            ),
                          MessagePayloadView(
                            message: message,
                            payload: payload,
                            maxWidth: bodyMaxWidth,
                            imagePreviewItems: imagePreviewItems,
                            imagePreviewId:
                                imagePreviewId ?? _fallbackImagePreviewId(),
                            voicePlayer: voicePlayer,
                            noteStrokeLoader: noteStrokeLoader,
                            onNoteDraftReady: onNoteDraftReady,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Align(
                            alignment: Alignment.centerRight,
                            child: MessageMeta(
                              text: _metaText(),
                              receipt: readReceipt,
                              onReceiptTap: onReadReceiptTap,
                              foreground: foreground,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        final interactiveBubble = MessageHoverActions(
          mine: mine,
          copyTarget: copyTarget,
          onCopy: copyTarget == null
              ? null
              : () => _copyToClipboard(context, copyTarget),
          onReply: replyAction,
          onForward: forwardAction,
          onRevoke: revokeAction,
          child: bubble,
        );
        final replyableBubble = replyAction == null
            ? interactiveBubble
            : SwipeReplyGesture(
                mine: mine,
                onReply: replyAction,
                child: interactiveBubble,
              );

        return Padding(
          padding: EdgeInsets.fromLTRB(left, topPad, right, bottomPad),
          child: mine || avatarSlot == 0
              ? Align(
                  alignment: mine
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: replyableBubble,
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    SizedBox(
                      width: avatarSlot,
                      child: showSenderAvatar && clusterPosition.endsCluster
                          ? ChatAvatar(
                              title: _senderLabel(),
                              avatarUrl: senderAvatarUrl,
                              isGroup: false,
                              size: AppLayout.avatarSm,
                            )
                          : null,
                    ),
                    SizedBox(width: avatarGap),
                    replyableBubble,
                  ],
                ),
        );
      },
    );
  }

  BorderRadius _bubbleRadius(bool mine) {
    const round = Radius.circular(AppRadii.bubble);
    const joined = Radius.circular(AppRadii.bubbleJoin);
    const tail = Radius.circular(AppRadii.bubbleTail);
    return BorderRadius.only(
      topLeft: !mine && !clusterPosition.startsCluster ? joined : round,
      topRight: mine && !clusterPosition.startsCluster ? joined : round,
      bottomLeft: !mine
          ? clusterPosition.endsCluster
                ? tail
                : joined
          : round,
      bottomRight: mine
          ? clusterPosition.endsCluster
                ? tail
                : joined
          : round,
    );
  }

  bool _showKindHint(ChatMessagePayload payload) {
    return payload.type == ChatMessagePayloadType.json ||
        (message.kind == MessageKind.unknown &&
            message.typeName.isNotEmpty &&
            message.typeName != MessageKind.unknown.wireName);
  }

  bool _isTightMedia(ChatMessagePayload payload) {
    return payload.type == ChatMessagePayloadType.image ||
        payload.type == ChatMessagePayloadType.video ||
        payload.type == ChatMessagePayloadType.note;
  }

  String _senderLabel() {
    final name = senderName?.trim();
    if (name != null && name.isNotEmpty) return name;
    return message.fromId.toString();
  }

  String _metaText() {
    final time = message.createdAt;
    final timeText = time == null ? '?' : formatClockTime(time);
    final status = _statusText();
    return '$timeText$status';
  }

  String _fallbackImagePreviewId() {
    if (message.msgId > 0) return 'msg:${message.msgId}';
    if (message.token.isNotEmpty) return 'token:${message.token}';
    return 'local:${message.sessionId}:${message.createdTime}:${message.fromId}';
  }

  String _statusText() {
    final normalized = message.status.trim().toUpperCase();
    if (normalized.isEmpty || normalized == 'OK' || normalized == 'SENT') {
      return '';
    }
    return ' · $normalized';
  }

  bool _canRevoke(bool mine) {
    return mine && onRevoke != null && message.msgId > 0 && !message.isRevoked;
  }

  String _revokeText(bool mine) {
    final operatorId = int.tryParse(message.statusOperator.trim()) ?? 0;
    if (message.sessionType != SessionType.group) {
      return mine ? '您撤回了一条消息' : '对方撤回了一条消息';
    }

    if (mine) {
      return operatorId == currentUserId ? '您撤回了一条消息' : '群主撤回了您的一条消息';
    }

    final name = _senderLabel();
    if (operatorId == message.fromId) {
      return '$name撤回了一条消息';
    }
    if (operatorId == currentUserId) {
      return '您撤回了$name的一条消息';
    }
    return '群主撤回了$name的一条消息';
  }

  Future<void> _showMessageMenu(
    BuildContext context,
    Offset globalPosition,
    ChatMessagePayload payload,
  ) async {
    final copyTarget = _copyTarget(payload);
    final mine = message.isMine(currentUserId);
    final canRevoke = _canRevoke(mine);
    final items = <PopupMenuEntry<MessageAction>>[
      if (onReply != null)
        PopupMenuItem(
          value: MessageAction.reply,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.reply, size: 18),
              const SizedBox(width: 10),
              const Text('回复'),
            ],
          ),
        ),
      if (onForward != null)
        const PopupMenuItem(
          value: MessageAction.forward,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.forward, size: 18),
              SizedBox(width: 10),
              Text('转发'),
            ],
          ),
        ),
      if (copyTarget != null)
        PopupMenuItem(
          value: MessageAction.copy,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.copy, size: 18),
              const SizedBox(width: 10),
              Text(copyTarget.label),
            ],
          ),
        ),
      if (canRevoke)
        const PopupMenuItem(
          value: MessageAction.revoke,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.undo, size: 18),
              SizedBox(width: 10),
              Text('撤回'),
            ],
          ),
        ),
    ];
    if (items.isEmpty) return;

    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final result = await showMenu<MessageAction>(
      context: context,
      position: RelativeRect.fromRect(
        Rect.fromLTWH(globalPosition.dx, globalPosition.dy, 1, 1),
        Offset.zero & overlay.size,
      ),
      items: items,
    );

    if (result == MessageAction.reply) {
      onReply?.call(message);
      return;
    }
    if (result == MessageAction.revoke) {
      onRevoke?.call(message);
      return;
    }
    if (result == MessageAction.forward) {
      onForward?.call(message);
      return;
    }
    if (result != MessageAction.copy || copyTarget == null) return;
    if (!context.mounted) return;
    await _copyToClipboard(context, copyTarget);
  }

  Future<void> _copyToClipboard(
    BuildContext context,
    MessageCopyTarget copyTarget,
  ) async {
    await Clipboard.setData(ClipboardData(text: copyTarget.text));
    if (!context.mounted) return;
    AppFeedback.success(
      context,
      copyTarget.confirmation,
      duration: const Duration(milliseconds: 1400),
    );
  }

  MessageCopyTarget? _copyTarget(ChatMessagePayload payload) {
    final url = payload.url.trim();
    return switch (payload.type) {
      ChatMessagePayloadType.empty => null,
      ChatMessagePayloadType.image when url.isNotEmpty => MessageCopyTarget(
        label: '复制图片链接',
        text: url,
        confirmation: '已复制图片链接',
      ),
      ChatMessagePayloadType.audio when url.isNotEmpty => MessageCopyTarget(
        label: '复制语音链接',
        text: url,
        confirmation: '已复制语音链接',
      ),
      ChatMessagePayloadType.video when url.isNotEmpty => MessageCopyTarget(
        label: '复制视频链接',
        text: url,
        confirmation: '已复制视频链接',
      ),
      ChatMessagePayloadType.note when url.isNotEmpty => MessageCopyTarget(
        label: '复制笔记链接',
        text: url,
        confirmation: '已复制笔记链接',
      ),
      ChatMessagePayloadType.file when url.isNotEmpty => MessageCopyTarget(
        label: '复制文件链接',
        text: url,
        confirmation: '已复制文件链接',
      ),
      ChatMessagePayloadType.json when payload.raw.trim().isNotEmpty =>
        MessageCopyTarget(
          label: '复制原始内容',
          text: payload.raw.trim(),
          confirmation: '已复制内容',
        ),
      _ when payload.text.trim().isNotEmpty => MessageCopyTarget(
        label: '复制文本',
        text: payload.text.trim(),
        confirmation: '已复制文本',
      ),
      _ => null,
    };
  }
}

class _RevokedMessageNotice extends StatelessWidget {
  const _RevokedMessageNotice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        ),
      ),
    );
  }
}

class _BubbleWidthBox extends StatelessWidget {
  const _BubbleWidthBox({required this.shrinkWrap, required this.child});

  final bool shrinkWrap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!shrinkWrap) return child;
    return IntrinsicWidth(child: child);
  }
}

class _SenderName extends StatelessWidget {
  const _SenderName({required this.name, required this.foreground});

  final String name;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
      child: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: foreground.withValues(alpha: AppOpacity.strong),
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _KindHint extends StatelessWidget {
  const _KindHint({required this.message, required this.foreground});

  final ChatMessage message;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: foreground.withValues(alpha: AppOpacity.faint),
        borderRadius: BorderRadius.circular(AppRadii.sm),
      ),
      child: Text(
        message.typeName,
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: foreground),
      ),
    );
  }
}
