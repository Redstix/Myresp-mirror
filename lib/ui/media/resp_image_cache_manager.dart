import 'package:flutter/foundation.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';

class RespImageCacheManager extends CacheManager {
  RespImageCacheManager._()
    : super(
        Config(
          key,
          stalePeriod: const Duration(days: 30),
          maxNrOfCacheObjects: 1000,
        ),
      );

  static const key = 'resp_image_cache';

  static final RespImageCacheManager instance = RespImageCacheManager._();

  Future<RespImageCacheStats> stats() async {
    try {
      await config.repo.open();
      final objects = await config.repo.getAllObjects();
      var totalBytes = 0;
      for (final object in objects) {
        final recordedLength = object.length;
        if (recordedLength != null && recordedLength > 0) {
          totalBytes += recordedLength;
          continue;
        }
        if (kIsWeb) continue;
        try {
          final file = await config.fileSystem.createFile(object.relativePath);
          if (await file.exists()) {
            totalBytes += await file.length();
          }
        } catch (_) {
          // Keep stats best-effort. Cache cleanup must not depend on this.
        }
      }
      return RespImageCacheStats(
        objects: objects.length,
        totalBytes: totalBytes,
        totalBytesKnown: !kIsWeb,
      );
    } catch (_) {
      return const RespImageCacheStats(
        objects: 0,
        totalBytes: 0,
        totalBytesKnown: false,
      );
    }
  }
}

class RespImageCacheStats {
  const RespImageCacheStats({
    required this.objects,
    required this.totalBytes,
    required this.totalBytesKnown,
  });

  final int objects;
  final int totalBytes;
  final bool totalBytesKnown;
}
