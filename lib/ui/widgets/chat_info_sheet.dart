import 'package:flutter/material.dart';

import '../../core/xy_constants.dart';
import '../../data/models.dart';
import '../../state/conversation_controller.dart';
import '../../state/group_management_controller.dart';
import '../theme/app_dimens.dart';
import '../util/app_date_picker.dart';
import '../util/app_feedback.dart';
import 'app_sheet_scaffold.dart';
import 'chat_info_sections.dart';
import 'group_management_views.dart';
import 'message_type_filter.dart';

Future<void> showChatInfoSheet({
  required BuildContext context,
  required ConversationController controller,
  required GroupManagementController groupManagementController,
  required ValueChanged<ChatMessage> onRevealMessage,
  required ValueChanged<ChatMessageTypeFilter> onBrowseMessageType,
  required Future<OlderMessagesLoadResult> Function({int count}) onLoadOlder,
  required bool reachedHistoryStart,
}) {
  return showAppSheet<void>(
    context: context,
    builder: (context) => ChatInfoSheet(
      controller: controller,
      groupManagementController: groupManagementController,
      onRevealMessage: onRevealMessage,
      onBrowseMessageType: onBrowseMessageType,
      onLoadOlder: onLoadOlder,
      reachedHistoryStart: reachedHistoryStart,
    ),
  );
}

class ChatInfoSheet extends StatefulWidget {
  const ChatInfoSheet({
    super.key,
    required this.controller,
    required this.groupManagementController,
    required this.onRevealMessage,
    required this.onBrowseMessageType,
    required this.onLoadOlder,
    required this.reachedHistoryStart,
  });

  final ConversationController controller;
  final GroupManagementController groupManagementController;
  final ValueChanged<ChatMessage> onRevealMessage;
  final ValueChanged<ChatMessageTypeFilter> onBrowseMessageType;
  final Future<OlderMessagesLoadResult> Function({int count}) onLoadOlder;
  final bool reachedHistoryStart;

  @override
  State<ChatInfoSheet> createState() => _ChatInfoSheetState();
}

class _ChatInfoSheetState extends State<ChatInfoSheet> {
  var _loadingOlder = false;
  late bool _reachedHistoryStart = widget.reachedHistoryStart;
  var _dateSearchBusy = false;
  String? _dateSearchMessage;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        widget.controller,
        widget.groupManagementController,
      ]),
      builder: (context, _) {
        final thread = widget.controller.selectedThread;
        if (thread == null) {
          return const AppSheetScaffold(
            title: '聊天信息',
            child: SizedBox(height: 240),
          );
        }

        final group = widget.controller.groupFor(thread.session);
        final tabs = thread.isGroup ? 3 : 2;
        return DefaultTabController(
          length: tabs,
          child: AppSheetScaffold(
            title: thread.title,
            subtitle: chatInfoSubtitle(thread),
            leading: ChatInfoAvatar(thread: thread),
            maxWidth: 760,
            bodyPadding: EdgeInsets.zero,
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.76,
              child: Column(
                children: [
                  ChatInfoTabBar(isGroup: thread.isGroup),
                  const Divider(height: 1),
                  Expanded(
                    child: TabBarView(
                      children: [
                        ChatSettingsPane(
                          thread: thread,
                          error: widget
                              .controller
                              .conversationStatus
                              .threadSettingsError,
                          busy:
                              widget
                                  .controller
                                  .conversationStatus
                                  .threadSettingsStatus ==
                              LoadStatus.loading,
                          onPinnedChanged: _setPinned,
                          onMutedChanged: _setMuted,
                        ),
                        ChatMessageToolsPane(
                          messages: widget.controller.messages,
                          busy: _dateSearchBusy,
                          message: _dateSearchMessage,
                          onPickDate: _pickDate,
                          onBrowse: _closeAndBrowseType,
                        ),
                        if (thread.isGroup)
                          ChatGroupMembersPane(
                            group: group,
                            members:
                                group?.activeMembers.toList(growable: false) ??
                                const <GroupMember>[],
                            contactDirectory:
                                widget.controller.contactDirectory,
                            currentUserId: widget.controller.currentUserId,
                            busy: widget.groupManagementController.busy,
                            error: widget.groupManagementController.error,
                            message: widget.groupManagementController.message,
                            onRename: group == null
                                ? null
                                : () => _rename(group),
                            onAddMembers: group == null
                                ? null
                                : () => _manageMembers(
                                    group,
                                    GroupMemberPickerMode.add,
                                  ),
                            onRemoveMembers: group == null
                                ? null
                                : () => _manageMembers(
                                    group,
                                    GroupMemberPickerMode.remove,
                                  ),
                            onLeave: group == null ? null : () => _leave(group),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _setPinned(bool value) async {
    final ok = await widget.controller.setSelectedThreadPinned(value);
    if (!mounted || ok) return;
    _showOperationError();
  }

  Future<void> _setMuted(bool value) async {
    final ok = await widget.controller.setSelectedThreadMuted(value);
    if (!mounted || ok) return;
    _showOperationError();
  }

  void _showOperationError() {
    AppFeedback.error(
      context,
      widget.controller.conversationStatus.threadSettingsError ?? '操作失败',
      duration: const Duration(milliseconds: 1600),
    );
  }

  Future<void> _rename(GroupInfo group) async {
    widget.groupManagementController.clearFeedback();
    await showRenameGroupDialog(
      context: context,
      controller: widget.groupManagementController,
      group: group,
    );
  }

  Future<void> _manageMembers(
    GroupInfo group,
    GroupMemberPickerMode mode,
  ) async {
    widget.groupManagementController.clearFeedback();
    await showGroupMemberPicker(
      context: context,
      controller: widget.groupManagementController,
      group: group,
      contactDirectory: widget.controller.contactDirectory,
      currentUserId: widget.controller.currentUserId,
      mode: mode,
    );
  }

  Future<void> _leave(GroupInfo group) async {
    widget.groupManagementController.clearFeedback();
    final owner = widget.groupManagementController.isOwner(group);
    final selectedSync = await showLeaveOrDissolveGroupDialog(
      context: context,
      owner: owner,
    );
    if (selectedSync == null || !mounted) return;
    final ok = await widget.groupManagementController.leaveOrDissolve(
      group.session,
      syncDeleteHistory: selectedSync,
    );
    if (ok && mounted) Navigator.of(context).pop();
  }

  Future<void> _pickDate() async {
    final messages = widget.controller.messages;
    final latest = messages.isEmpty ? DateTime.now() : messages.last.createdAt;
    final picked = await showChineseDatePicker(
      context: context,
      initialDate: clampChatInfoDate(latest ?? DateTime.now()),
      firstDate: DateTime(2016),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) await _revealDate(picked);
  }

  Future<void> _revealDate(DateTime date) async {
    setState(() {
      _dateSearchBusy = true;
      _dateSearchMessage = null;
    });

    ChatMessage? target;
    var exactMatch = false;
    try {
      target = firstChatMessageOnDate(widget.controller.messages, date);
      exactMatch = target != null;
      target ??= await widget.controller.findCachedMessageOnDate(date: date);
      exactMatch = exactMatch || target != null;
      while (mounted && target == null) {
        if (!shouldLoadOlderForChatInfoDate(
          widget.controller.messages,
          date,
          reachedHistoryStart: _reachedHistoryStart,
        )) {
          break;
        }
        final loaded = await _loadOlder(
          count: XYConstants.maxChatHistoryPageSize,
        );
        if (!loaded) break;
        target = firstChatMessageOnDate(widget.controller.messages, date);
        exactMatch = target != null;
      }
      target ??= nearestChatMessageToDate(widget.controller.messages, date);
      target ??= await widget.controller.findNearestCachedMessageToDate(
        date: date,
      );
    } finally {
      if (mounted) setState(() => _dateSearchBusy = false);
    }

    if (!mounted) return;
    if (target == null) {
      setState(() => _dateSearchMessage = '未找到附近消息');
      return;
    }
    if (!exactMatch && target.createdAt != null) {
      AppFeedback.info(
        context,
        '${chatInfoDateText(date)} 没有匹配消息，已定位到 '
        '${chatInfoDateText(target.createdAt!)} 附近消息',
        duration: AppDurations.emphasis,
      );
    }
    Navigator.of(context).pop();
    widget.onRevealMessage(target);
  }

  Future<bool> _loadOlder({int count = 50}) async {
    if (_loadingOlder || _reachedHistoryStart) return false;
    setState(() => _loadingOlder = true);
    var result = OlderMessagesLoadResult.none;
    try {
      result = await widget.onLoadOlder(count: count);
    } finally {
      if (mounted) {
        setState(() {
          _loadingOlder = false;
          if (result.reachedHistoryStart) _reachedHistoryStart = true;
        });
      }
    }
    return result.changed;
  }

  void _closeAndBrowseType(ChatMessageTypeFilter filter) {
    Navigator.of(context).pop();
    widget.onBrowseMessageType(filter);
  }
}
