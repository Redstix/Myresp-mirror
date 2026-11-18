import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../data/note_message.dart';
import '../media/image_gallery_preview.dart';
import '../media/image_preview_item.dart';
import '../media/note_message_preview.dart';
import '../media/resp_image_cache_manager.dart';
import '../media/video_message_preview.dart';
import '../media/voice_message_player.dart';
import '../theme/app_dimens.dart';
import '../theme/app_palette.dart';

class MessagePayloadView extends StatelessWidget {
  const MessagePayloadView({
    super.key,
    required this.message,
    required this.payload,
    required this.maxWidth,
    required this.imagePreviewItems,
    required this.imagePreviewId,
    this.voicePlayer,
    this.noteStrokeLoader,
    this.onNoteDraftReady,
  });

  final ChatMessage message;
  final ChatMessagePayload payload;
  final double maxWidth;
  final List<ImagePreviewItem> imagePreviewItems;
  final String imagePreviewId;
  final VoiceMessagePlayer? voicePlayer;
  final NoteStrokeLoader? noteStrokeLoader;
  final Future<bool> Function(NoteMessageDraft draft)? onNoteDraftReady;

  @override
  Widget build(BuildContext context) {
    return switch (payload.type) {
      ChatMessagePayloadType.image => _ImagePayload(
        payload: payload,
        maxWidth: maxWidth,
        previewItems: imagePreviewItems,
        previewId: imagePreviewId,
      ),
      ChatMessagePayloadType.audio => _VoicePayload(
        messageId: _voiceMessageId(message),
        payload: payload,
        maxWidth: maxWidth,
        player: voicePlayer ?? PlatformVoiceMessagePlayer.instance,
      ),
      ChatMessagePayloadType.video => VideoMessagePreview(
        payload: payload,
        maxWidth: maxWidth,
      ),
      ChatMessagePayloadType.note => NoteMessagePreview(
        payload: payload,
        maxWidth: maxWidth,
        strokeLoader: noteStrokeLoader,
        onDraftReady: onNoteDraftReady,
      ),
      ChatMessagePayloadType.file => _FilePayload(payload: payload),
      _ => Text(payload.text),
    };
  }

  String _voiceMessageId(ChatMessage message) {
    if (message.msgId > 0) return 'msg:${message.msgId}';
    if (message.token.isNotEmpty) return 'token:${message.token}';
    return 'local:${message.sessionId}:${message.createdTime}:${message.fromId}';
  }
}

class _VoicePayload extends StatelessWidget {
  const _VoicePayload({
    required this.messageId,
    required this.payload,
    required this.maxWidth,
    required this.player,
  });

  static const _minWidth = 148.0;
  static const _maxWidth = 260.0;

  final String messageId;
  final ChatMessagePayload payload;
  final double maxWidth;
  final VoiceMessagePlayer player;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: player,
      builder: (context, _) {
        final active = player.isActive(messageId);
        final status = active ? player.status : VoicePlaybackStatus.idle;
        final playing = status == VoicePlaybackStatus.playing;
        final loading = status == VoicePlaybackStatus.loading;
        final error = status == VoicePlaybackStatus.error;
        final width = _displayWidth(maxWidth, payload.audioLengthSeconds);
        final progress = _progress(active);
        final scheme = Theme.of(context).colorScheme;
        final textStyle = Theme.of(context).textTheme.bodyMedium;

        return Semantics(
          button: true,
          label: '播放语音消息',
          child: InkWell(
            borderRadius: BorderRadius.circular(AppRadii.md),
            onTap: () => player.toggle(id: messageId, url: payload.url),
            child: SizedBox(
              width: width,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.xxs),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _VoicePlayIcon(
                          loading: loading,
                          playing: playing,
                          error: error,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                            child: LinearProgressIndicator(
                              minHeight: AppSpacing.xs + AppSpacing.xxs,
                              value: progress,
                              backgroundColor: scheme.onSurface.withValues(
                                alpha: AppOpacity.border,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text(_durationLabel(active), style: textStyle),
                      ],
                    ),
                    if (error && player.errorMessage.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        player.errorMessage,
                        style: Theme.of(
                          context,
                        ).textTheme.bodySmall?.copyWith(color: scheme.error),
                      ),
                    ] else if (payload.showAudioText &&
                        payload.audioText.trim().isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        payload.audioText.trim(),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: DefaultTextStyle.of(
                            context,
                          ).style.color?.withValues(alpha: AppOpacity.strong),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  double _displayWidth(double limit, int seconds) {
    final boundedLimit = math.min(math.max(limit, _minWidth), _maxWidth);
    final normalized = seconds <= 0 ? 0.2 : (seconds / 60).clamp(0.0, 1.0);
    final width = _minWidth + (_maxWidth - _minWidth) * normalized;
    return math.min(width, boundedLimit);
  }

  double? _progress(bool active) {
    if (!active) return 0;
    final duration = player.duration;
    if (duration.inMilliseconds <= 0) return null;
    return (player.position.inMilliseconds / duration.inMilliseconds)
        .clamp(0.0, 1.0)
        .toDouble();
  }

  String _durationLabel(bool active) {
    final duration = active && player.duration.inSeconds > 0
        ? player.duration.inSeconds
        : payload.audioLengthSeconds;
    if (duration <= 0) return '--"';
    return '$duration"';
  }
}

class _VoicePlayIcon extends StatelessWidget {
  const _VoicePlayIcon({
    required this.loading,
    required this.playing,
    required this.error,
  });

  final bool loading;
  final bool playing;
  final bool error;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return const SizedBox.square(
        dimension: AppIconSize.lg,
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.xxs),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return Icon(
      error
          ? Icons.error_outline
          : playing
          ? Icons.stop_rounded
          : Icons.play_arrow_rounded,
      size: AppIconSize.lg,
    );
  }
}

class _ImagePayload extends StatelessWidget {
  const _ImagePayload({
    required this.payload,
    required this.maxWidth,
    required this.previewItems,
    required this.previewId,
  });

  static const _fallbackWidth = 220.0;
  static const _fallbackAspectRatio = 4 / 3;
  static const _maxDisplayWidth = 280.0;
  static const _maxDisplayHeight = 360.0;
  static const _minDisplaySide = 88.0;
  static const _minAspectRatio = 0.48;
  static const _maxAspectRatio = 2.4;

  final ChatMessagePayload payload;
  final double maxWidth;
  final List<ImagePreviewItem> previewItems;
  final String previewId;

  @override
  Widget build(BuildContext context) {
    final url = payload.url.trim();
    if (!_isNetworkUrl(url)) {
      return SelectableText(payload.text);
    }

    final targetSize = _ImagePayloadSize.from(
      sourceWidth: payload.width,
      sourceHeight: payload.height,
      maxWidth: maxWidth,
    );

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadii.sm),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showImageGalleryPreview(
          context,
          items: previewItems.isEmpty
              ? [ImagePreviewItem(id: previewId, url: url)]
              : previewItems,
          initialId: previewId,
        ),
        child: SizedBox(
          width: targetSize.width,
          height: targetSize.height,
          child: CachedNetworkImage(
            imageUrl: url,
            cacheManager: RespImageCacheManager.instance,
            fit: BoxFit.cover,
            fadeInDuration: const Duration(milliseconds: 120),
            placeholder: (context, _) => _ImagePlaceholder(size: targetSize),
            errorWidget: (context, _, _) => _ImageError(text: payload.text),
          ),
        ),
      ),
    );
  }

  bool _isNetworkUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }
}

class _ImagePayloadSize {
  const _ImagePayloadSize(this.width, this.height);

  final double width;
  final double height;

  static _ImagePayloadSize from({
    required int sourceWidth,
    required int sourceHeight,
    required double maxWidth,
  }) {
    final widthLimit = math.max(
      1.0,
      math.min(maxWidth, _ImagePayload._maxDisplayWidth),
    );
    if (sourceWidth <= 0 || sourceHeight <= 0) {
      final width = math.min(widthLimit, _ImagePayload._fallbackWidth);
      final height = (width / _ImagePayload._fallbackAspectRatio)
          .clamp(_ImagePayload._minDisplaySide, _ImagePayload._maxDisplayHeight)
          .toDouble();
      return _ImagePayloadSize(width, height);
    }

    final source = _normalizeSourceSize(sourceWidth, sourceHeight);
    var width = source.width;
    var height = source.height;
    final downscale = math.min(
      1.0,
      math.min(widthLimit / width, _ImagePayload._maxDisplayHeight / height),
    );
    width *= downscale;
    height *= downscale;

    if (width < _ImagePayload._minDisplaySide ||
        height < _ImagePayload._minDisplaySide) {
      final upscale = math.max(
        _ImagePayload._minDisplaySide / width,
        _ImagePayload._minDisplaySide / height,
      );
      final boundedUpscale = math.min(
        upscale,
        math.min(widthLimit / width, _ImagePayload._maxDisplayHeight / height),
      );
      if (boundedUpscale > 1) {
        width *= boundedUpscale;
        height *= boundedUpscale;
      }
    }

    return _ImagePayloadSize(width, height);
  }

  static _ImagePayloadSize _normalizeSourceSize(int width, int height) {
    final sourceWidth = width.toDouble();
    final sourceHeight = height.toDouble();
    final aspectRatio = sourceWidth / sourceHeight;
    final normalizedAspectRatio = aspectRatio
        .clamp(_ImagePayload._minAspectRatio, _ImagePayload._maxAspectRatio)
        .toDouble();
    if (aspectRatio < _ImagePayload._minAspectRatio) {
      return _ImagePayloadSize(
        sourceHeight * normalizedAspectRatio,
        sourceHeight,
      );
    }
    if (aspectRatio > _ImagePayload._maxAspectRatio) {
      return _ImagePayloadSize(
        sourceWidth,
        sourceWidth / normalizedAspectRatio,
      );
    }
    return _ImagePayloadSize(sourceWidth, sourceHeight);
  }
}

class _ImagePlaceholder extends StatelessWidget {
  const _ImagePlaceholder({required this.size});

  final _ImagePayloadSize size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(color: context.palette.skeletonBase),
      child: SizedBox(
        width: size.width,
        height: size.height,
        child: Center(
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: scheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _ImageError extends StatelessWidget {
  const _ImageError({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(color: scheme.errorContainer),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.broken_image_outlined, color: scheme.onErrorContainer),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                text == '[图片]' ? '图片加载失败' : text,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onErrorContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilePayload extends StatelessWidget {
  const _FilePayload({required this.payload});

  final ChatMessagePayload payload;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final details = [
      if (payload.suffix.isNotEmpty) payload.suffix,
      if (payload.fileDescription.isNotEmpty) payload.fileDescription,
      if (payload.businessId.isNotEmpty) payload.businessId,
    ].join(' · ');

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.insert_drive_file_outlined, size: 28),
        const SizedBox(width: 10),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(
                payload.text,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (details.isNotEmpty) ...[
                const SizedBox(height: 4),
                SelectableText(details, style: theme.textTheme.bodySmall),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
