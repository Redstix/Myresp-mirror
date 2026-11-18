import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../theme/app_dimens.dart';
import 'resp_image_cache_manager.dart';
import 'video_preview_route.dart';

class VideoMessagePreview extends StatelessWidget {
  const VideoMessagePreview({
    super.key,
    required this.payload,
    required this.maxWidth,
  });

  static const _aspectRatio = 16 / 9;
  static const _maxDisplayWidth = 300.0;

  final ChatMessagePayload payload;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final videoUrl = payload.url.trim();
    if (!_isUsableUrl(videoUrl)) {
      return SelectableText(payload.text);
    }

    final width = maxWidth.clamp(1.0, _maxDisplayWidth).toDouble();
    final height = width / _aspectRatio;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadii.sm),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showVideoMessagePreview(context, payload: payload),
        child: SizedBox(
          width: width,
          height: height,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _VideoPoster(payload: payload),
              const _VideoScrim(),
              const Center(child: _VideoPlayButton()),
              Positioned(
                left: AppSpacing.sm,
                right: AppSpacing.sm,
                bottom: AppSpacing.sm,
                child: _VideoMeta(payload: payload),
              ),
            ],
          ),
        ),
      ),
    );
  }

  bool _isUsableUrl(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null) return false;
    return (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }
}

Future<void> showVideoMessagePreview(
  BuildContext context, {
  required ChatMessagePayload payload,
}) {
  return Navigator.of(context).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.black,
      pageBuilder: (context, animation, secondaryAnimation) =>
          VideoPreviewRoute(payload: payload),
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        return FadeTransition(opacity: animation, child: child);
      },
    ),
  );
}

class _VideoPoster extends StatelessWidget {
  const _VideoPoster({required this.payload});

  final ChatMessagePayload payload;

  @override
  Widget build(BuildContext context) {
    final thumbnailUrl = payload.thumbnailUrl.trim();
    if (_isNetworkUrl(thumbnailUrl)) {
      return CachedNetworkImage(
        imageUrl: thumbnailUrl,
        cacheManager: RespImageCacheManager.instance,
        fit: BoxFit.cover,
        fadeInDuration: const Duration(milliseconds: 120),
        errorWidget: (context, _, _) => const _VideoFallbackPoster(),
      );
    }
    return const _VideoFallbackPoster();
  }

  bool _isNetworkUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }
}

class _VideoFallbackPoster extends StatelessWidget {
  const _VideoFallbackPoster();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(color: scheme.surfaceContainerHighest),
      child: Icon(
        Icons.movie_outlined,
        size: 44,
        color: scheme.onSurfaceVariant,
      ),
    );
  }
}

class _VideoScrim extends StatelessWidget {
  const _VideoScrim();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.08),
            Colors.black.withValues(alpha: 0.42),
          ],
        ),
      ),
    );
  }
}

class _VideoPlayButton extends StatelessWidget {
  const _VideoPlayButton();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.48),
        shape: BoxShape.circle,
      ),
      child: const Padding(
        padding: EdgeInsets.all(10),
        child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 34),
      ),
    );
  }
}

class _VideoMeta extends StatelessWidget {
  const _VideoMeta({required this.payload});

  final ChatMessagePayload payload;

  @override
  Widget build(BuildContext context) {
    final fileSize = _formatBytes(payload.fileSizeBytes);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.videocam_outlined, size: 16, color: Colors.white),
        const SizedBox(width: 5),
        Text(
          fileSize == null ? '视频' : '视频 · $fileSize',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  String? _formatBytes(int value) {
    if (value <= 0) return null;
    const units = ['B', 'KB', 'MB', 'GB'];
    var size = value.toDouble();
    var unit = 0;
    while (size >= 1024 && unit < units.length - 1) {
      size /= 1024;
      unit++;
    }
    final text = unit == 0 ? size.toStringAsFixed(0) : size.toStringAsFixed(1);
    return '$text ${units[unit]}';
  }
}
