import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_controller_provider.dart';
import 'conversation_controller.dart';

final conversationControllerProvider = Provider<ConversationController>((ref) {
  return ref.read(appControllerProvider).conversation;
});
