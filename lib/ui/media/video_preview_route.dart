import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:video_player/video_player.dart' as platform_video;

import '../../data/models.dart';
import 'video_transport_controls.dart';

class VideoPreviewRoute extends StatelessWidget {
  const VideoPreviewRoute({super.key, required this.payload});

  final ChatMessagePayload payload;

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return _AndroidVideoPreviewRoute(payload: payload);
    }
    return _MediaKitVideoPreviewRoute(payload: payload);
  }
}

class _MediaKitVideoPreviewRoute extends StatefulWidget {
  const _MediaKitVideoPreviewRoute({required this.payload});

  final ChatMessagePayload payload;

  @override
  State<_MediaKitVideoPreviewRoute> createState() =>
      _MediaKitVideoPreviewRouteState();
}

class _MediaKitVideoPreviewRouteState
    extends State<_MediaKitVideoPreviewRoute> {
  static const _pointerRevealThrottle = Duration(milliseconds: 120);

  late final Player _player;
  late final VideoController _controller;
  late final Future<void> _initialize;
  var _controlsVisible = true;
  var _lastPointerReveal = DateTime.fromMillisecondsSinceEpoch(0);
  Timer? _hideTimer;
  StreamSubscription<bool>? _playingSub;

  @override
  void initState() {
    super.initState();
    _player = Player();
    _controller = VideoController(_player);
    _initialize = _player.open(Media(widget.payload.url.trim())).then((_) {
      _scheduleControlsHide();
    });
    _playingSub = _player.stream.playing.listen((playing) {
      if (!mounted) return;
      if (playing) {
        _scheduleControlsHide();
      } else {
        _hideTimer?.cancel();
        setState(() => _controlsVisible = true);
      }
    });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    unawaited(_playingSub?.cancel());
    unawaited(_player.dispose());
    super.dispose();
  }

  void _toggleControls() {
    setState(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) _scheduleControlsHide();
  }

  void _showControlsTemporarily() {
    if (!_controlsVisible) {
      setState(() => _controlsVisible = true);
    }
    _scheduleControlsHide();
  }

  void _showControlsFromPointer({bool immediate = false}) {
    final now = DateTime.now();
    if (!immediate &&
        _controlsVisible &&
        now.difference(_lastPointerReveal) < _pointerRevealThrottle) {
      return;
    }
    _lastPointerReveal = now;
    _showControlsTemporarily();
  }

  void _scheduleControlsHide() {
    _hideTimer?.cancel();
    if (!_player.state.playing) return;
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _player.state.playing) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: MouseRegion(
        onEnter: (_) => _showControlsFromPointer(immediate: true),
        onHover: (_) => _showControlsFromPointer(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _toggleControls,
          child: Stack(
            children: [
              Center(
                child: FutureBuilder<void>(
                  future: _initialize,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const CircularProgressIndicator(
                        color: Colors.white,
                      );
                    }
                    if (snapshot.hasError) {
                      return const _VideoPreviewError();
                    }
                    return Video(
                      controller: _controller,
                      controls: NoVideoControls,
                      fill: Colors.black,
                    );
                  },
                ),
              ),
              _VideoPreviewChrome(
                visible: _controlsVisible,
                controller: _controller,
                onInteraction: _showControlsTemporarily,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AndroidVideoPreviewRoute extends StatefulWidget {
  const _AndroidVideoPreviewRoute({required this.payload});

  final ChatMessagePayload payload;

  @override
  State<_AndroidVideoPreviewRoute> createState() =>
      _AndroidVideoPreviewRouteState();
}

class _AndroidVideoPreviewRouteState extends State<_AndroidVideoPreviewRoute> {
  static const _pointerRevealThrottle = Duration(milliseconds: 120);

  late final platform_video.VideoPlayerController _controller;
  late final Future<void> _initialize;
  var _controlsVisible = true;
  var _lastPointerReveal = DateTime.fromMillisecondsSinceEpoch(0);
  var _playing = false;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _controller = platform_video.VideoPlayerController.networkUrl(
      Uri.parse(widget.payload.url.trim()),
    )..addListener(_handleVideoStateChanged);
    _initialize = _controller.initialize().then((_) async {
      await _controller.play();
      _scheduleControlsHide();
    });
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _controller
      ..removeListener(_handleVideoStateChanged)
      ..dispose();
    super.dispose();
  }

  void _handleVideoStateChanged() {
    final playing = _controller.value.isPlaying;
    if (playing == _playing) return;
    _playing = playing;
    if (!mounted) return;
    if (playing) {
      _scheduleControlsHide();
    } else {
      _hideTimer?.cancel();
      setState(() => _controlsVisible = true);
    }
  }

  void _toggleControls() {
    setState(() => _controlsVisible = !_controlsVisible);
    if (_controlsVisible) _scheduleControlsHide();
  }

  void _showControlsTemporarily() {
    if (!_controlsVisible) {
      setState(() => _controlsVisible = true);
    }
    _scheduleControlsHide();
  }

  void _showControlsFromPointer({bool immediate = false}) {
    final now = DateTime.now();
    if (!immediate &&
        _controlsVisible &&
        now.difference(_lastPointerReveal) < _pointerRevealThrottle) {
      return;
    }
    _lastPointerReveal = now;
    _showControlsTemporarily();
  }

  void _scheduleControlsHide() {
    _hideTimer?.cancel();
    if (!_controller.value.isPlaying) return;
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _controller.value.isPlaying) {
        setState(() => _controlsVisible = false);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: MouseRegion(
        onEnter: (_) => _showControlsFromPointer(immediate: true),
        onHover: (_) => _showControlsFromPointer(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _toggleControls,
          child: Stack(
            children: [
              Center(
                child: FutureBuilder<void>(
                  future: _initialize,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const CircularProgressIndicator(
                        color: Colors.white,
                      );
                    }
                    if (snapshot.hasError || _controller.value.hasError) {
                      return const _VideoPreviewError();
                    }
                    return ValueListenableBuilder<
                      platform_video.VideoPlayerValue
                    >(
                      valueListenable: _controller,
                      builder: (context, value, _) {
                        final aspectRatio = value.aspectRatio <= 0
                            ? 16 / 9
                            : value.aspectRatio;
                        return AspectRatio(
                          aspectRatio: aspectRatio,
                          child: platform_video.VideoPlayer(_controller),
                        );
                      },
                    );
                  },
                ),
              ),
              _AndroidVideoPreviewChrome(
                visible: _controlsVisible,
                controller: _controller,
                onInteraction: _showControlsTemporarily,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VideoPreviewChrome extends StatelessWidget {
  const _VideoPreviewChrome({
    required this.visible,
    required this.controller,
    required this.onInteraction,
  });

  final bool visible;
  final VideoController controller;
  final VoidCallback onInteraction;

  @override
  Widget build(BuildContext context) {
    final player = controller.player;
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        child: Stack(
          children: [
            const Positioned.fill(child: _VideoControlGradient()),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: VideoGlassIconButton(
                    tooltip: '关闭',
                    icon: Icons.close,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ),
              ),
            ),
            Center(
              child: StreamBuilder<bool>(
                stream: player.stream.playing,
                initialData: player.state.playing,
                builder: (context, snapshot) {
                  final playing = snapshot.data ?? false;
                  return AnimatedScale(
                    scale: playing ? 0.86 : 1,
                    duration: const Duration(milliseconds: 160),
                    child: LargeVideoPlayButton(
                      playing: playing,
                      onPressed: () {
                        player.playOrPause();
                        onInteraction();
                      },
                    ),
                  );
                },
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.48),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  child: VideoTransportPanel(
                    player: player,
                    onInteraction: onInteraction,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AndroidVideoPreviewChrome extends StatelessWidget {
  const _AndroidVideoPreviewChrome({
    required this.visible,
    required this.controller,
    required this.onInteraction,
  });

  final bool visible;
  final platform_video.VideoPlayerController controller;
  final VoidCallback onInteraction;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        child: Stack(
          children: [
            const Positioned.fill(child: _VideoControlGradient()),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Align(
                  alignment: Alignment.topLeft,
                  child: VideoGlassIconButton(
                    tooltip: '关闭',
                    icon: Icons.close,
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                ),
              ),
            ),
            Center(
              child: ValueListenableBuilder<platform_video.VideoPlayerValue>(
                valueListenable: controller,
                builder: (context, value, _) {
                  final playing = value.isPlaying;
                  return AnimatedScale(
                    scale: playing ? 0.86 : 1,
                    duration: const Duration(milliseconds: 160),
                    child: LargeVideoPlayButton(
                      playing: playing,
                      onPressed: () {
                        playing ? controller.pause() : controller.play();
                        onInteraction();
                      },
                    ),
                  );
                },
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Container(
                  margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.48),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  child: _AndroidVideoTransportPanel(
                    controller: controller,
                    onInteraction: onInteraction,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AndroidVideoTransportPanel extends StatelessWidget {
  const _AndroidVideoTransportPanel({
    required this.controller,
    required this.onInteraction,
  });

  final platform_video.VideoPlayerController controller;
  final VoidCallback onInteraction;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<platform_video.VideoPlayerValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final position = value.position;
        final duration = value.duration;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _AndroidTransportControls(
              controller: controller,
              value: value,
              onReplay: () {
                _seekRelative(const Duration(seconds: -10), value);
                onInteraction();
              },
              onForward: () {
                _seekRelative(const Duration(seconds: 10), value);
                onInteraction();
              },
              onInteraction: onInteraction,
            ),
            const SizedBox(height: 6),
            _AndroidVideoSeekBar(
              position: position,
              duration: duration,
              onSeek: (next) {
                controller.seekTo(next);
                onInteraction();
              },
            ),
          ],
        );
      },
    );
  }

  void _seekRelative(Duration delta, platform_video.VideoPlayerValue value) {
    final duration = value.duration;
    final current = value.position;
    final targetMillis = (current + delta).inMilliseconds.clamp(
      0,
      duration.inMilliseconds <= 0
          ? current.inMilliseconds
          : duration.inMilliseconds,
    );
    controller.seekTo(Duration(milliseconds: targetMillis.toInt()));
  }
}

class _AndroidTransportControls extends StatelessWidget {
  const _AndroidTransportControls({
    required this.controller,
    required this.value,
    required this.onReplay,
    required this.onForward,
    required this.onInteraction,
  });

  final platform_video.VideoPlayerController controller;
  final platform_video.VideoPlayerValue value;
  final VoidCallback onReplay;
  final VoidCallback onForward;
  final VoidCallback onInteraction;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 300;
        final time = _VideoTimeLabel(
          position: value.position,
          duration: value.duration,
        );
        final buttons = _AndroidTransportButtons(
          controller: controller,
          playing: value.isPlaying,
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

class _AndroidTransportButtons extends StatelessWidget {
  const _AndroidTransportButtons({
    required this.controller,
    required this.playing,
    required this.onReplay,
    required this.onForward,
    required this.onInteraction,
  });

  final platform_video.VideoPlayerController controller;
  final bool playing;
  final VoidCallback onReplay;
  final VoidCallback onForward;
  final VoidCallback onInteraction;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        VideoGlassIconButton(
          tooltip: playing ? '暂停' : '播放',
          icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
          onPressed: () {
            playing ? controller.pause() : controller.play();
            onInteraction();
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
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

class _AndroidVideoSeekBar extends StatelessWidget {
  const _AndroidVideoSeekBar({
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

class _VideoControlGradient extends StatelessWidget {
  const _VideoControlGradient();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.50),
            Colors.transparent,
            Colors.transparent,
            Colors.black.withValues(alpha: 0.68),
          ],
          stops: const [0, 0.22, 0.58, 1],
        ),
      ),
    );
  }
}

class _VideoPreviewError extends StatelessWidget {
  const _VideoPreviewError();

  @override
  Widget build(BuildContext context) {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.error_outline, color: Colors.white, size: 32),
        SizedBox(height: 10),
        Text('视频加载失败', style: TextStyle(color: Colors.white)),
      ],
    );
  }
}
