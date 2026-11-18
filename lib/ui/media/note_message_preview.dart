import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../../data/note_message.dart';
import '../../data/note_strokes.dart';
import '../note/note_editor_route.dart';
import '../theme/app_dimens.dart';
import '../util/app_feedback.dart';
import 'resp_image_cache_manager.dart';

typedef NoteStrokeLoader =
    Future<NoteStrokeDocument?> Function(ChatMessagePayload payload);
typedef NoteDraftSender = Future<bool> Function(NoteMessageDraft draft);

class NoteMessagePreview extends StatelessWidget {
  const NoteMessagePreview({
    super.key,
    required this.payload,
    required this.maxWidth,
    this.strokeLoader,
    this.onDraftReady,
  });

  static const _fallbackWidth = 220.0;
  static const _fallbackAspectRatio = 0.74;
  static const _maxDisplayWidth = 280.0;
  static const _maxDisplayHeight = 360.0;
  static const _minDisplaySide = 96.0;

  final ChatMessagePayload payload;
  final double maxWidth;
  final NoteStrokeLoader? strokeLoader;
  final NoteDraftSender? onDraftReady;

  @override
  Widget build(BuildContext context) {
    final thumbnailUrl = payload.url.trim();
    if (!_isNetworkUrl(thumbnailUrl) && strokeLoader == null) {
      return SelectableText(payload.text);
    }

    final targetSize = _NotePreviewSize.from(
      sourceWidth: payload.width,
      sourceHeight: payload.height,
      maxWidth: maxWidth,
    );

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadii.sm),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: strokeLoader == null ? null : () => _openEditor(context),
        child: SizedBox(
          width: targetSize.width,
          height: targetSize.height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _NoteImageFallback(
                url: thumbnailUrl,
                targetSize: targetSize,
                text: payload.text,
              ),
              Positioned(
                left: AppSpacing.sm,
                bottom: AppSpacing.sm,
                child: _NoteBadge(
                  noteId: payload.noteId,
                  editable: strokeLoader != null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openEditor(BuildContext context) async {
    final loader = strokeLoader;
    if (loader == null) return;

    NoteStrokeDocument? document;
    try {
      document = await loader(payload);
    } catch (_) {
      if (context.mounted) {
        AppFeedback.error(context, '笔记笔迹加载失败');
      }
      return;
    }

    if (!context.mounted) return;
    if (document == null) {
      AppFeedback.error(context, '笔记笔迹为空');
      return;
    }
    final draft = await showNoteEditorRoute(context, initialDocument: document);
    if (draft == null || onDraftReady == null) return;
    final sent = await onDraftReady!(draft);
    if (!context.mounted || sent) return;
    AppFeedback.error(context, '笔记发送失败');
  }

  bool _isNetworkUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }
}

class _NoteImageFallback extends StatelessWidget {
  const _NoteImageFallback({
    required this.url,
    required this.targetSize,
    required this.text,
  });

  final String url;
  final _NotePreviewSize targetSize;
  final String text;

  @override
  Widget build(BuildContext context) {
    if (!_isNetworkUrl(url)) {
      return _NoteError(text: text);
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        CachedNetworkImage(
          imageUrl: url,
          cacheManager: RespImageCacheManager.instance,
          fit: BoxFit.cover,
          fadeInDuration: const Duration(milliseconds: 120),
          placeholder: (context, _) => _NotePlaceholder(
            width: targetSize.width,
            height: targetSize.height,
          ),
          errorWidget: (context, _, _) => _NoteError(text: text),
        ),
        const _NoteScrim(),
      ],
    );
  }
}

class _NotePreviewSize {
  const _NotePreviewSize(this.width, this.height);

  final double width;
  final double height;

  static _NotePreviewSize from({
    required int sourceWidth,
    required int sourceHeight,
    required double maxWidth,
  }) {
    final widthLimit = math.max(
      1.0,
      math.min(maxWidth, NoteMessagePreview._maxDisplayWidth),
    );
    if (sourceWidth <= 0 || sourceHeight <= 0) {
      final width = math.min(widthLimit, NoteMessagePreview._fallbackWidth);
      final height = (width / NoteMessagePreview._fallbackAspectRatio)
          .clamp(
            NoteMessagePreview._minDisplaySide,
            NoteMessagePreview._maxDisplayHeight,
          )
          .toDouble();
      return _NotePreviewSize(width, height);
    }

    var width = sourceWidth.toDouble();
    var height = sourceHeight.toDouble();
    final downscale = math.min(
      1.0,
      math.min(
        widthLimit / width,
        NoteMessagePreview._maxDisplayHeight / height,
      ),
    );
    width *= downscale;
    height *= downscale;

    if (width < NoteMessagePreview._minDisplaySide ||
        height < NoteMessagePreview._minDisplaySide) {
      final upscale = math.max(
        NoteMessagePreview._minDisplaySide / width,
        NoteMessagePreview._minDisplaySide / height,
      );
      final boundedUpscale = math.min(
        upscale,
        math.min(
          widthLimit / width,
          NoteMessagePreview._maxDisplayHeight / height,
        ),
      );
      if (boundedUpscale > 1) {
        width *= boundedUpscale;
        height *= boundedUpscale;
      }
    }
    return _NotePreviewSize(width, height);
  }
}

class _NoteBadge extends StatelessWidget {
  const _NoteBadge({required this.noteId, required this.editable});

  final int noteId;
  final bool editable;

  @override
  Widget build(BuildContext context) {
    final label = noteId > 0 ? '笔记 #$noteId' : '笔记';
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.58),
        borderRadius: BorderRadius.circular(AppRadii.pill),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.edit_note_outlined, size: 16, color: Colors.white),
            const SizedBox(width: AppSpacing.xs),
            Text(
              editable ? '$label · 编辑' : label,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoteScrim extends StatelessWidget {
  const _NoteScrim();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black.withValues(alpha: 0.30)],
        ),
      ),
    );
  }
}

bool _isNetworkUrl(String value) {
  final uri = Uri.tryParse(value);
  return uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty;
}

class _NotePlaceholder extends StatelessWidget {
  const _NotePlaceholder({required this.width, required this.height});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(color: scheme.surfaceContainerHighest),
      child: SizedBox(
        width: width,
        height: height,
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

class _NoteError extends StatelessWidget {
  const _NoteError({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(color: scheme.errorContainer),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.edit_note_outlined, color: scheme.onErrorContainer),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                text == '[笔记]' ? '笔记加载失败' : text,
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
