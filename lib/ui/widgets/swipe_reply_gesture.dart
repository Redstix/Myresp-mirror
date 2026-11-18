import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class SwipeReplyGesture extends StatefulWidget {
  const SwipeReplyGesture({
    super.key,
    required this.mine,
    required this.onReply,
    required this.child,
  });

  final bool mine;
  final VoidCallback onReply;
  final Widget child;

  @override
  State<SwipeReplyGesture> createState() => _SwipeReplyGestureState();
}

class _SwipeReplyGestureState extends State<SwipeReplyGesture>
    with SingleTickerProviderStateMixin {
  static const _triggerDistance = 56.0;
  static const _maxDistance = 76.0;
  static const _minimumHorizontalIntent = 24.0;
  static const _directionLockRatio = 1.4;
  static const _dragDevices = <PointerDeviceKind>{
    PointerDeviceKind.touch,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
    PointerDeviceKind.unknown,
  };

  late final AnimationController _resetController;

  double _dragOffset = 0;
  double _resetStart = 0;
  bool _ignoreNextDragUpdate = false;

  @override
  void initState() {
    super.initState();
    _resetController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 170),
    )..addListener(_tickReset);
  }

  @override
  void dispose() {
    _resetController.dispose();
    super.dispose();
  }

  void _handleDragStart(DragStartDetails details) {
    _resetController.stop();
    _ignoreNextDragUpdate = true;
    if (_dragOffset == 0) return;
    setState(() => _dragOffset = 0);
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    _resetController.stop();
    if (_ignoreNextDragUpdate) {
      _ignoreNextDragUpdate = false;
      return;
    }
    final delta = details.primaryDelta ?? details.delta.dx;
    final next = (_dragOffset + delta).clamp(-_maxDistance, _maxDistance);
    if (next == _dragOffset) return;
    setState(() => _dragOffset = next);
  }

  void _handleDragEnd(DragEndDetails details) {
    _ignoreNextDragUpdate = false;
    final shouldReply = _dragOffset.abs() >= _triggerDistance;
    if (shouldReply) {
      HapticFeedback.selectionClick();
      widget.onReply();
    }
    _animateBack();
  }

  void _handleDragCancel() {
    _ignoreNextDragUpdate = false;
    _animateBack();
  }

  void _animateBack() {
    if (_dragOffset == 0) return;
    _resetStart = _dragOffset;
    _resetController.forward(from: 0);
  }

  void _tickReset() {
    final progress = Curves.easeOutCubic.transform(_resetController.value);
    setState(() => _dragOffset = _resetStart * (1 - progress));
  }

  @override
  Widget build(BuildContext context) {
    final progress = (_dragOffset.abs() / _triggerDistance)
        .clamp(0.0, 1.0)
        .toDouble();
    final revealLeft = _dragOffset == 0 ? !widget.mine : _dragOffset > 0;
    return RawGestureDetector(
      behavior: HitTestBehavior.translucent,
      gestures: {
        _ReplyHorizontalDragGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<
              _ReplyHorizontalDragGestureRecognizer
            >(
              () => _ReplyHorizontalDragGestureRecognizer(
                supportedDevices: _dragDevices,
              ),
              (recognizer) {
                recognizer
                  ..dragStartBehavior = DragStartBehavior.start
                  ..minimumHorizontalIntent = _minimumHorizontalIntent
                  ..directionLockRatio = _directionLockRatio
                  ..onStart = _handleDragStart
                  ..onUpdate = _handleDragUpdate
                  ..onEnd = _handleDragEnd
                  ..onCancel = _handleDragCancel;
              },
            ),
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                opacity: progress,
                child: Align(
                  alignment: revealLeft
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Transform.scale(
                      scale: 0.82 + progress * 0.18,
                      child: _SwipeReplyIndicator(
                        active: progress >= 1,
                        mirror: !revealLeft,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Transform.translate(
            offset: Offset(_dragOffset, 0),
            child: widget.child,
          ),
        ],
      ),
    );
  }
}

class _ReplyHorizontalDragGestureRecognizer
    extends HorizontalDragGestureRecognizer {
  _ReplyHorizontalDragGestureRecognizer({super.supportedDevices});

  double minimumHorizontalIntent = 24;
  double directionLockRatio = 1.4;

  final Map<int, Offset> _globalDeltaByPointer = {};

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _globalDeltaByPointer[event.pointer] = Offset.zero;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      _globalDeltaByPointer[event.pointer] =
          (_globalDeltaByPointer[event.pointer] ?? Offset.zero) + event.delta;
    }
    super.handleEvent(event);
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _globalDeltaByPointer.remove(event.pointer);
    }
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) {
    if (_globalDeltaByPointer.isEmpty) return false;

    final delta = _globalDeltaByPointer.values.reduce(
      (best, current) => current.dx.abs() > best.dx.abs() ? current : best,
    );
    final horizontal = delta.dx.abs();
    final vertical = delta.dy.abs();
    final horizontalSlop = math.max(
      minimumHorizontalIntent,
      computeHitSlop(pointerDeviceKind, gestureSettings),
    );
    return horizontal > horizontalSlop &&
        horizontal > vertical * directionLockRatio;
  }
}

class _SwipeReplyIndicator extends StatelessWidget {
  const _SwipeReplyIndicator({required this.active, required this.mirror});

  final bool active;
  final bool mirror;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = active ? scheme.primary : scheme.secondaryContainer;
    final foreground = active ? scheme.onPrimary : scheme.onSecondaryContainer;
    return DecoratedBox(
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: SizedBox.square(
        dimension: 34,
        child: Center(
          child: Transform.flip(
            flipX: mirror,
            child: Icon(Icons.reply, size: 18, color: foreground),
          ),
        ),
      ),
    );
  }
}
