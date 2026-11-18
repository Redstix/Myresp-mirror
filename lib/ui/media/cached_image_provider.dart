import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/widgets.dart';

import 'resp_image_cache_manager.dart';

ImageProvider? cachedNetworkImageProvider(String url) {
  final normalized = normalizedCacheableImageUrl(url);
  if (normalized == null) return null;
  return CachedNetworkImageProvider(
    normalized,
    cacheManager: RespImageCacheManager.instance,
  );
}

String? normalizedCacheableImageUrl(String url) {
  final trimmed = url.trim();
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null || uri.host.isEmpty) return null;
  if (uri.scheme != 'http' && uri.scheme != 'https') return null;
  return trimmed;
}
