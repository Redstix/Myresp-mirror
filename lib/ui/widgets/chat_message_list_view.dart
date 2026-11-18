import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../data/models.dart';
import '../../data/note_message.dart';
import '../../data/note_strokes.dart';
import '../../data/read_receipts.dart';
import '../../state/conversation_controller.dart' show LoadStatus;
import '../media/image_preview_item.dart';
import '../theme/app_dimens.dart';
import 'adaptive_scrollbar.dart';
import 'app_skeleton.dart';
import 'chat_detail_chrome.dart';
import 'chat_message_display_data.dart';
import 'chat_message_list_chrome.dart';
import 'group_read_receipt_sheet.dart';
import 'message_bubble.dart';
import 'message_type_filter.dart';

/// 聊天消息滚动列表：渲染加载/空态、reverse 的 [ScrollablePositionedList] 与
/// 「回到最新」浮钮，并把每个展示项装配成对应 chrome / [MessageBubble]。
///
/// 这是纯视图层：所有数据查找已在 [ChatMessageDisplayData] 完成，滚动控制器与
/// 各项交互都由外壳（`chat_detail.dart`）拥有并经回调注入；本控件不持有状态。
class ChatMessageListView extends StatelessWidget {
  const ChatMessageListView({
    super.key,
    required this.displayData,
    required this.messagesStatus,
    required this.hasSourceMessages,
    required this.hasMessageTypeFilter,
    required this.messageTypeFilter,
    required this.loadingOlder,
    required this.reachedHistoryStart,
    required this.currentUserId,
    required this.senderProfiles,
    required this.showSenderNames,
    required this.showJumpToLatest,
    required this.pendingNewMessages,
    required this.itemScrollController,
    required this.itemPositionsListener,
    required this.onScrollToLatest,
    required this.onScheduleTypeFilterHistoryLoad,
    required this.readReceiptFor,
    required this.isMessageHighlighted,
    required this.resolveNoteStrokes,
    required this.onReply,
    required this.onForward,
    required this.onRevoke,
    required this.onQuoteTap,
    required this.onNoteDraftReady,
  });

  final ChatMessageDisplayData displayData;
  final LoadStatus messagesStatus;
  final bool hasSourceMessages;
  final bool hasMessageTypeFilter;
  final ChatMessageTypeFilter messageTypeFilter;
  final bool loadingOlder;
  final bool reachedHistoryStart;
  final int currentUserId;
  final Map<int, ContactProfile> senderProfiles;
  final bool showSenderNames;
  final bool showJumpToLatest;
  final int pendingNewMessages;
  final ItemScrollController itemScrollController;
  final ItemPositionsListener itemPositionsListener;
  final VoidCallback onScrollToLatest;
  final VoidCallback onScheduleTypeFilterHistoryLoad;
  final MessageReadReceipt? Function(ChatMessage message) readReceiptFor;
  final bool Function(String messageKey) isMessageHighlighted;
  final Future<NoteStrokeDocument?> Function(
    ChatMessagePayload payload, {
    SessionRef? session,
  })
  resolveNoteStrokes;
  final ValueChanged<ChatMessage> onReply;
  final ValueChanged<ChatMessage> onForward;
  final ValueChanged<ChatMessage> onRevoke;
  final ValueChanged<ChatMessageQuote> onQuoteTap;
  final Future<bool> Function(NoteMessageDraft draft) onNoteDraftReady;

  @override
  Widget build(BuildContext context) {
    if (messagesStatus == LoadStatus.loading && !hasSourceMessages) {
      return const ChatWallpaper(child: MessageListSkeleton());
    }
    if (!hasSourceMessages) {
      return const ChatWallpaper(child: Center(child: EmptyMessageList()));
    }

    final displayedMessages = displayData.messages;
    if (hasMessageTypeFilter) {
      onScheduleTypeFilterHistoryLoad();
    }
    if (displayedMessages.isEmpty) {
      return ChatWallpaper(
        child: Center(
          child: ChatTypeFilteredEmptyState(
            filter: messageTypeFilter,
            loadingOlder: loadingOlder,
            reachedHistoryStart: reachedHistoryStart,
          ),
        ),
      );
    }

    final items = displayData.items;
    final imagePreviewItems = displayData.imagePreviewItems;

    return ChatWallpaper(
      child: Stack(
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final width = math.min(
                constraints.maxWidth,
                AppLayout.chatContentMaxWidth,
              );
              return Center(
                child: SizedBox(
                  width: width,
                  height: constraints.maxHeight,
                  child: AdaptiveScrollbar(
                    child: ScrollablePositionedList.builder(
                      itemScrollController: itemScrollController,
                      itemPositionsListener: itemPositionsListener,
                      reverse: true,
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.sm,
                      ),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        // reverse 列表：index 0 在底部（最新），故倒序取用。
                        final item = items[items.length - 1 - index];
                        return _buildItem(context, item, imagePreviewItems);
                      },
                    ),
                  ),
                ),
              );
            },
          ),
          if (showJumpToLatest)
            Align(
              alignment: Alignment.bottomRight,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: JumpToLatestButton(
                  newMessagesCount: pendingNewMessages,
                  onPressed: onScrollToLatest,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildItem(
    BuildContext context,
    ChatMessageListItem item,
    List<ImagePreviewItem> imagePreviewItems,
  ) {
    if (item is HistoryHeaderItem) {
      return ChatHistoryHeader(
        loading: loadingOlder,
        reachedStart: reachedHistoryStart,
      );
    }
    if (item is MessageDateItem) {
      return ChatDateSeparator(date: item.date);
    }
    if (item is UnreadSeparatorItem) {
      return ChatUnreadSeparator(count: item.count);
    }
    if (item is MessageBubbleItem) {
      final senderProfile = senderProfiles[item.message.fromId];
      final readReceipt = readReceiptFor(item.message);
      final messageKey = chatMessageKey(item.message);
      return MessageBubble(
        key: ValueKey('message:$messageKey'),
        message: item.message,
        currentUserId: currentUserId,
        senderName: senderProfile?.displayName,
        senderAvatarUrl: senderProfile?.avatar ?? '',
        showSenderName: showSenderNames,
        reserveSenderAvatar: showSenderNames,
        showSenderAvatar: showSenderNames,
        clusterPosition: item.clusterPosition,
        contactDirectory: senderProfiles,
        imagePreviewItems: imagePreviewItems,
        imagePreviewId: messageKey,
        readReceipt: readReceipt,
        onReadReceiptTap: readReceipt?.kind == MessageReadReceiptKind.group
            ? (receipt) => showGroupReadReceiptSheet(
                context: context,
                receipt: receipt,
                contactDirectory: senderProfiles,
              )
            : null,
        highlighted: isMessageHighlighted(messageKey),
        onReply: onReply,
        onForward: onForward,
        onRevoke: onRevoke,
        onQuoteTap: onQuoteTap,
        noteStrokeLoader: (payload) =>
            resolveNoteStrokes(payload, session: item.message.session),
        onNoteDraftReady: onNoteDraftReady,
      );
    }
    return const SizedBox.shrink();
  }
}
