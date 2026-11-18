import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';

class VideoTransportPanel extends StatelessWidget {
  const VideoTransportPanel({
    super.key,
    required this.player,
    required this.onInteraction,
  });

  final Player player;
  final VoidCallback onInteraction;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Duration>(
      stream: player.stream.position,
      initialData: player.state.position,
      builder: (context, positionSnapshot) {
        return StreamBuilder<Duration>(
          stream: player.stream.duration,
          initialData: player.state.duration,
          builder: (context, durationSnapshot) {
            final position = positionSnapshot.data ?? Duration.zero;
            final duration = durationSnapshot.data ?? Duration.zero;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _TransportControls(
                  player: player,
                  position: position,
                  duration: duration,
                  onReplay: () {
                    _seekRelative(const Duration(seconds: -10));
                    onInteraction();
                  },
                  onForward: () {
                    _seekRelative(const Duration(seconds: 10));
                    onInteraction();
                  },
                  onInteraction: onInteraction,
                ),
                const SizedBox(height: 6),
                _VideoSeekBar(
                  position: position,
                  duration: duration,
                  onSeek: (next) {
                    player.seek(next);
                    onInteraction();
                  },
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _seekRelative(Duration delta) {
    final duration = player.state.duration;
    final current = player.state.position;
    final targetMillis = (current + delta).inMilliseconds.clamp(
      0,
      duration.inMilliseconds <= 0
          ? current.inMilliseconds
          : duration.inMilliseconds,
    );
    player.seek(Duration(milliseconds: targetMillis.toInt()));
  }
}

class _TransportControls extends StatelessWidget {
  const _TransportControls({
    required this.player,
    required this.position,
    required this.duration,
    required this.onReplay,
    required this.onForward,
    required this.onInteraction,
  });

  final Player player;
  final Duration position;
  final Duration duration;
  final VoidCallback onReplay;
  final VoidCallback onForward;
  final VoidCallback onInteraction;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 300;
        final time = _VideoTimeLabel(position: position, duration: duration);
        final buttons = _TransportButtons(
          player: player,
          onReplay: onReplay,
          onForward: onForward,
          onInteraction: onInteraction,
        );

        if (compact) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(alignment: Alignment.centerRight, child: time),
              const SizedBox(height: 6),
              buttons,
            ],
          );
        }

        return Row(
          children: [
            buttons,
            const SizedBox(width: 10),
            Expanded(
              child: Align(alignment: Alignment.centerRight, child: time),
            ),
          ],
        );
      },
    );
  }
}

class _TransportButtons extends StatelessWidget {
  const _TransportButtons({
    required this.player,
    required this.onReplay,
    required this.onForward,
    required this.onInteraction,
  });

  final Player player;
  final VoidCallback onReplay;
  final VoidCallback onForward;
  final VoidCallback onInteraction;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        StreamBuilder<bool>(
          stream: player.stream.playing,
          initialData: player.state.playing,
          builder: (context, snapshot) {
            final playing = snapshot.data ?? false;
            return VideoGlassIconButton(
              tooltip: playing ? '暂停' : '播放',
              icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
              onPressed: () {
                player.playOrPause();
                onInteraction();
              },
            );
          },
        ),
        const SizedBox(width: 8),
        VideoGlassIconButton(
          tooltip: '后退 10 秒',
          icon: Icons.replay_10_rounded,
          onPressed: onReplay,
        ),
        const SizedBox(width: 4),
        VideoGlassIconButton(
          tooltip: '前进 10 秒',
          icon: Icons.forward_10_rounded,
          onPressed: onForward,
        ),
      ],
    );
  }
}

class _VideoTimeLabel extends StatelessWidget {
  const _VideoTimeLabel({required this.position, required this.duration});

  final Duration position;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return Text(
      '${formatVideoDuration(position)} / ${formatVideoDuration(duration)}',
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.end,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
        color: Colors.white,
        fontFeatures: const [ui.FontFeature.tabularFigures()],
      ),
    );
  }
}

class _VideoSeekBar extends StatelessWidget {
  const _VideoSeekBar({
    required this.position,
    required this.duration,
    required this.onSeek,
  });

  final Duration position;
  final Duration duration;
  final ValueChanged<Duration> onSeek;

  @override
  Widget build(BuildContext context) {
    final max = duration.inMilliseconds <= 0
        ? 1.0
        : duration.inMilliseconds.toDouble();
    final value = position.inMilliseconds.clamp(0, max.toInt());
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 4,
        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
        activeTrackColor: Colors.white,
        inactiveTrackColor: Colors.white24,
        thumbColor: Colors.white,
      ),
      child: Slider(
        min: 0,
        max: max,
        value: value.toDouble(),
        onChanged: duration.inMilliseconds <= 0
            ? null
            : (next) => onSeek(Duration(milliseconds: next.round())),
      ),
    );
  }
}

class VideoGlassIconButton extends StatelessWidget {
  const VideoGlassIconButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white.withValues(alpha: 0.14),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox.square(
            dimension: 40,
            child: Icon(icon, color: Colors.white, size: 23),
          ),
        ),
      ),
    );
  }
}

class LargeVideoPlayButton extends StatelessWidget {
  const LargeVideoPlayButton({
    super.key,
    required this.playing,
    required this.onPressed,
  });

  final bool playing;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.44),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onPressed,
        child: SizedBox.square(
          dimension: 72,
          child: Icon(
            playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
            color: Colors.white,
            size: 46,
          ),
        ),
      ),
    );
  }
}

String formatVideoDuration(Duration duration) {
  if (duration.inMilliseconds <= 0) return '0:00';
  final totalSeconds = duration.inSeconds;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
  return '$minutes:${seconds.toString().padLeft(2, '0')}';
}
