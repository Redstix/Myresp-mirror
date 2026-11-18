import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/models.dart';
import '../../data/upload_progress.dart';
import '../../state/conversation_controller.dart';
import '../theme/app_dimens.dart';
import 'chat_composer_attachment_menu.dart';

class ChatComposer extends StatefulWidget {
  const ChatComposer({
    super.key,
    required this.controller,
    required this.draftController,
    required this.replyTo,
    required this.currentUserId,
    required this.contactDirectory,
    required this.onCancelReply,
    required this.onPickImage,
    required this.onPickVideo,
    required this.onPickNote,
    required this.onSend,
  });

  final ConversationController controller;
  final TextEditingController draftController;
  final ChatMessage? replyTo;
  final int currentUserId;
  final Map<int, ContactProfile> contactDirectory;
  final VoidCallback onCancelReply;
  final VoidCallback onPickImage;
  final VoidCallback onPickVideo;
  final VoidCallback onPickNote;
  final Future<void> Function() onSend;

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  static const _contentMaxWidth = AppLayout.chatContentMaxWidth;

  final _inputFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _inputFocusNode.onKeyEvent = _handleInputKeyEvent;
  }

  @override
  void didUpdateWidget(covariant ChatComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.replyTo != null && widget.replyTo != oldWidget.replyTo) {
      _inputFocusNode.requestFocus();
    }
  }

  @override
  void dispose() {
    _inputFocusNode.dispose();
    super.dispose();
  }

  KeyEventResult _handleInputKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) {
      return KeyEventResult.ignored;
    }

    if (event.logicalKey == LogicalKeyboardKey.escape &&
        widget.replyTo != null) {
      widget.onCancelReply();
      return KeyEventResult.handled;
    }

    if (event.logicalKey != LogicalKeyboardKey.enter) {
      return KeyEventResult.ignored;
    }

    if (HardwareKeyboard.instance.isShiftPressed) {
      return KeyEventResult.ignored;
    }

    final sending =
        widget.controller.conversationStatus.sendStatus == LoadStatus.loading;
    if (!sending && widget.draftController.text.trim().isNotEmpty) {
      _sendAndRefocus();
    }
    return KeyEventResult.handled;
  }

  Future<void> _sendAndRefocus() async {
    await widget.onSend();
    if (!mounted) return;
    _inputFocusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final status = widget.controller.conversationStatus;
    final uploading = status.uploadStatus == LoadStatus.loading;
    final sending = status.sendStatus == LoadStatus.loading;
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      elevation: AppElevation.level2,
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = math.min(constraints.maxWidth, _contentMaxWidth);
            return Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: width,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.replyTo != null)
                        _ReplyDraftPreview(
                          message: widget.replyTo!,
                          currentUserId: widget.currentUserId,
                          contactDirectory: widget.contactDirectory,
                          onCancel: widget.onCancelReply,
                        ),
                      AnimatedSwitcher(
                        duration: AppDurations.normal,
                        child: uploading
                            ? _ComposerActivity(progress: status.uploadProgress)
                            : const SizedBox.shrink(),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          ChatComposerAttachmentMenu(
                            enabled: !uploading && !sending,
                            busy: uploading,
                            onSelected: _handleAttachmentAction,
                          ),
                          Expanded(
                            child: TextField(
                              controller: widget.draftController,
                              focusNode: _inputFocusNode,
                              keyboardType: TextInputType.multiline,
                              textInputAction: TextInputAction.newline,
                              minLines: 1,
                              maxLines: 5,
                              decoration: const InputDecoration(
                                hintText: '输入消息',
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: AppSpacing.lg,
                                  vertical: AppSpacing.md,
                                ),
                              ),
                              onSubmitted: (_) {
                                if (!sending &&
                                    widget.draftController.text
                                        .trim()
                                        .isNotEmpty) {
                                  _sendAndRefocus();
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          ValueListenableBuilder<TextEditingValue>(
                            valueListenable: widget.draftController,
                            builder: (context, value, _) {
                              final canSend =
                                  value.text.trim().isNotEmpty && !sending;
                              return IconButton.filled(
                                tooltip: '发送',
                                onPressed: canSend ? _sendAndRefocus : null,
                                icon: sending
                                    ? const SizedBox.square(
                                        dimension: AppIconSize.sm,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.send),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _handleAttachmentAction(ChatComposerAttachmentAction action) {
    switch (action) {
      case ChatComposerAttachmentAction.image:
        widget.onPickImage();
      case ChatComposerAttachmentAction.video:
        widget.onPickVideo();
      case ChatComposerAttachmentAction.note:
        widget.onPickNote();
    }
  }
}

class _ReplyDraftPreview extends StatelessWidget {
  const _ReplyDraftPreview({
    required this.message,
    required this.currentUserId,
    required this.contactDirectory,
    required this.onCancel,
  });

  final ChatMessage message;
  final int currentUserId;
  final Map<int, ContactProfile> contactDirectory;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      margin: const EdgeInsets.fromLTRB(52, 0, 52, 7),
      padding: const EdgeInsets.fromLTRB(10, 7, 4, 7),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.62),
        borderRadius: BorderRadius.circular(AppRadii.md),
        border: Border(left: BorderSide(color: scheme.primary, width: 3)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '回复 ${_authorLabel()}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _contentLabel(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '取消回复',
            onPressed: onCancel,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close, size: 18),
          ),
        ],
      ),
    );
  }

  String _authorLabel() {
    if (message.fromId == currentUserId) return '我';
    final name = contactDirectory[message.fromId]?.displayName.trim();
    if (name != null && name.isNotEmpty) return name;
    return message.fromId.toString();
  }

  String _contentLabel() {
    final payload = message.payload;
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

class _ComposerActivity extends StatelessWidget {
  const _ComposerActivity({required this.progress});

  final UploadProgress? progress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final label = progress?.label.trim();
    final message = label == null || label.isEmpty ? '正在上传文件' : label;
    final percent = progress?.percent;
    final value = progress?.fraction;
    return Padding(
      padding: const EdgeInsets.fromLTRB(52, 0, 52, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox.square(
                dimension: 12,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  percent == null ? message : '$message $percent%',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          LinearProgressIndicator(
            value: value,
            minHeight: AppSpacing.xs,
            borderRadius: BorderRadius.circular(AppRadii.pill),
            backgroundColor: scheme.surfaceContainerHighest,
            color: scheme.primary,
          ),
        ],
      ),
    );
  }
}
