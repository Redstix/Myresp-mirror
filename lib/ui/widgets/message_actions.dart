import 'package:flutter/material.dart';

enum MessageAction { reply, forward, copy, revoke }

class MessageCopyTarget {
  const MessageCopyTarget({
    required this.label,
    required this.text,
    required this.confirmation,
  });

  final String label;
  final String text;
  final String confirmation;
}

class MessageHoverActions extends StatefulWidget {
  const MessageHoverActions({
    super.key,
    required this.mine,
    required this.child,
    this.copyTarget,
    this.onCopy,
    this.onReply,
    this.onForward,
    this.onRevoke,
  });

  final bool mine;
  final Widget child;
  final MessageCopyTarget? copyTarget;
  final VoidCallback? onCopy;
  final VoidCallback? onReply;
  final VoidCallback? onForward;
  final VoidCallback? onRevoke;

  @override
  State<MessageHoverActions> createState() => _MessageHoverActionsState();
}

class _MessageHoverActionsState extends State<MessageHoverActions> {
  bool _hovered = false;

  bool get _hasActions =>
      widget.onReply != null ||
      widget.onForward != null ||
      widget.onCopy != null ||
      widget.onRevoke != null;

  @override
  Widget build(BuildContext context) {
    if (!_hasActions) return widget.child;

    final actions = _QuickMessageActions(
      copyTarget: widget.copyTarget,
      onCopy: widget.onCopy,
      onReply: widget.onReply,
      onForward: widget.onForward,
      onRevoke: widget.onRevoke,
    );
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          widget.child,
          Positioned(
            top: 4,
            left: widget.mine ? 4 : null,
            right: widget.mine ? null : 4,
            child: _AnimatedHoverActions(visible: _hovered, child: actions),
          ),
        ],
      ),
    );
  }
}

class _AnimatedHoverActions extends StatelessWidget {
  const _AnimatedHoverActions({required this.visible, required this.child});

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: visible ? 1 : 0.96,
      duration: const Duration(milliseconds: 130),
      curve: Curves.easeOutCubic,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 110),
        child: IgnorePointer(ignoring: !visible, child: child),
      ),
    );
  }
}

class _QuickMessageActions extends StatelessWidget {
  const _QuickMessageActions({
    required this.copyTarget,
    required this.onCopy,
    required this.onReply,
    required this.onForward,
    required this.onRevoke,
  });

  final MessageCopyTarget? copyTarget;
  final VoidCallback? onCopy;
  final VoidCallback? onReply;
  final VoidCallback? onForward;
  final VoidCallback? onRevoke;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      elevation: 3,
      shadowColor: Colors.black.withValues(alpha: 0.16),
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onReply != null)
            IconButton(
              tooltip: '回复',
              visualDensity: VisualDensity.compact,
              onPressed: onReply,
              icon: const Icon(Icons.reply, size: 18),
            ),
          if (onForward != null)
            IconButton(
              tooltip: '转发',
              visualDensity: VisualDensity.compact,
              onPressed: onForward,
              icon: const Icon(Icons.forward, size: 18),
            ),
          if (copyTarget != null && onCopy != null)
            IconButton(
              tooltip: copyTarget!.label,
              visualDensity: VisualDensity.compact,
              onPressed: onCopy,
              icon: const Icon(Icons.copy, size: 18),
            ),
          if (onRevoke != null)
            IconButton(
              tooltip: '撤回',
              visualDensity: VisualDensity.compact,
              onPressed: onRevoke,
              icon: const Icon(Icons.undo, size: 18),
            ),
        ],
      ),
    );
  }
}
