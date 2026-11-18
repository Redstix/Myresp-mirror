import 'package:flutter/material.dart';

import '../media/cached_image_provider.dart';

class ChatAvatar extends StatelessWidget {
  const ChatAvatar({
    super.key,
    required this.title,
    required this.avatarUrl,
    required this.isGroup,
    this.size = 40,
    this.selected = false,
  });

  final String title;
  final String avatarUrl;
  final bool isGroup;
  final double size;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = isGroup
        ? [
            (scheme.primaryContainer, scheme.onPrimaryContainer),
            (scheme.secondaryContainer, scheme.onSecondaryContainer),
          ]
        : [
            (scheme.tertiaryContainer, scheme.onTertiaryContainer),
            (scheme.surfaceContainerHighest, scheme.onSurfaceVariant),
          ];
    final colors = palette[_hash(title) % palette.length];
    final imageProvider = cachedNetworkImageProvider(avatarUrl);
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: selected
          ? scheme.primary.withValues(alpha: 0.16)
          : colors.$1,
      foregroundColor: selected ? scheme.primary : colors.$2,
      backgroundImage: imageProvider,
      child: imageProvider == null
          ? Text(
              _initial(title),
              style: TextStyle(
                fontSize: size * 0.4,
                fontWeight: FontWeight.w700,
              ),
            )
          : null,
    );
  }

  int _hash(String value) {
    var hash = isGroup ? 17 : 23;
    for (final unit in value.codeUnits) {
      hash = 0x1fffffff & (hash + unit);
      hash = 0x1fffffff & (hash + ((0x0007ffff & hash) << 10));
      hash ^= hash >> 6;
    }
    return hash.abs();
  }

  String _initial(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return isGroup ? '#' : '?';
    return String.fromCharCode(trimmed.runes.first);
  }
}
