import 'package:flutter/widgets.dart';

import '../util/app_feedback.dart';

typedef AppFeedbackMessageSelector = String? Function();

class AppFeedbackListener extends StatefulWidget {
  const AppFeedbackListener({
    super.key,
    required this.listenable,
    required this.message,
    required this.tone,
    required this.child,
  });

  final Listenable listenable;
  final AppFeedbackMessageSelector message;
  final AppFeedbackTone tone;
  final Widget child;

  @override
  State<AppFeedbackListener> createState() => _AppFeedbackListenerState();
}

class _AppFeedbackListenerState extends State<AppFeedbackListener> {
  String? _lastMessage;

  @override
  void initState() {
    super.initState();
    widget.listenable.addListener(_handleChanged);
    _lastMessage = _normalizedMessage();
  }

  @override
  void didUpdateWidget(AppFeedbackListener oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.listenable != widget.listenable) {
      oldWidget.listenable.removeListener(_handleChanged);
      widget.listenable.addListener(_handleChanged);
      _lastMessage = _normalizedMessage();
    }
  }

  @override
  void dispose() {
    widget.listenable.removeListener(_handleChanged);
    super.dispose();
  }

  void _handleChanged() {
    final message = _normalizedMessage();
    if (message == null || message == _lastMessage) {
      _lastMessage = message;
      return;
    }
    _lastMessage = message;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AppFeedback.show(context, message: message, tone: widget.tone);
    });
  }

  String? _normalizedMessage() {
    final message = widget.message()?.trim();
    if (message == null || message.isEmpty) return null;
    return message;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
