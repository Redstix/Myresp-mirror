import 'dart:async';
import 'dart:ui' as ui;
import 'dart:math' as math;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:scrollable_positioned_list/scrollable_positioned_list.dart';

import '../../core/xy_constants.dart';
import '../../data/models.dart';
import '../../data/note_message.dart';
import '../../data/video_thumbnail_generator.dart';
import '../../state/conversation_controller.dart';
import '../../state/conversation_providers.dart';
import '../../state/controller_providers.dart';
import '../note/note_editor_route.dart';
import '../theme/app_dimens.dart';
import '../util/app_date_picker.dart';
import '../util/app_feedback.dart';
import 'chat_composer.dart';
import 'chat_detail_chrome.dart';
import 'chat_info_sheet.dart';
import 'chat_message_display_data.dart';
import 'chat_message_list_chrome.dart';
import 'chat_message_list_view.dart';
import 'message_forward_sheet.dart';
import 'message_type_filter.dart';
import 'status_banner.dart';

const double _messageRevealAlignment = 0.5;
const int _typeFilterMinimumResults = 12;
const Duration _messageRevealSuppression = Duration(milliseconds: 900);

class _OpenSearchIntent extends Intent {
  const _OpenSearchIntent();
}

class ChatDetail extends ConsumerStatefulWidget {
  const ChatDetail({super.key, this.onBack});

  final VoidCallback? onBack;

  @override
  ConsumerState<ChatDetail> createState() => _ChatDetailState();
}

class _ChatDetailState extends ConsumerState<ChatDetail> {
  final _draftController = TextEditingController();
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  final _itemScrollController = ItemScrollController();
  final _itemPositionsListener = ItemPositionsListener.create();
  final _videoThumbnailGenerator = VideoThumbnailGenerator();

  String? _activeThreadKey;
  String? _tailKey;
  String? _highlightedMessageKey;
  Timer? _highlightTimer;
  Timer? _historyAutoLoadSuppressTimer;
  Timer? _cacheSearchTimer;
  ChatMessageDisplayData? _displayDataCache;
  bool _typeFilterLoadScheduled = false;

  bool _searchOpen = false;
  List<String> _searchResultKeys = const [];
  int _activeSearchResult = -1;
  var _messageTypeFilter = ChatMessageTypeFilter.all;
  var _dateJumpBusy = false;

  bool _showJumpToLatest = false;
  int _pendingNewMessages = 0;
  int _initialUnreadCount = 0;
  ChatMessage? _replyTo;

  // 历史分页自动加载。
  bool _loadingOlder = false;
  bool _reachedHistoryStart = false;

  ConversationController get _controller {
    return ref.read(conversationControllerProvider);
  }

  List<ChatMessage> get _messages => _controller.messages;

  int get _messagesVersion => _controller.messagesVersion;

  ConversationUiStatus get _status => _controller.conversationStatus;

  Map<int, ContactProfile> get _senderProfiles => _controller.contactDirectory;

  @override
  void initState() {
    super.initState();
    _searchFocusNode.onKeyEvent = _handleSearchKeyEvent;
    _itemPositionsListener.itemPositions.addListener(
      _handleVisibleItemsChanged,
    );
    _searchController.addListener(_handleSearchQueryChanged);
  }

  @override
  void dispose() {
    _highlightTimer?.cancel();
    _historyAutoLoadSuppressTimer?.cancel();
    _cacheSearchTimer?.cancel();
    _searchController.removeListener(_handleSearchQueryChanged);
    _itemPositionsListener.itemPositions.removeListener(
      _handleVisibleItemsChanged,
    );
    _draftController.dispose();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => _buildConversation(context, controller),
    );
  }

  Widget _buildConversation(
    BuildContext context,
    ConversationController controller,
  ) {
    final thread = controller.selectedThread;
    final status = controller.conversationStatus;
    final currentUserId = controller.currentUserId;
    final senderProfiles = controller.contactDirectory;
    if (thread == null) {
      _activeThreadKey = null;
      _tailKey = null;
      _pendingNewMessages = 0;
      _messageTypeFilter = ChatMessageTypeFilter.all;
      _dateJumpBusy = false;
      _replyTo = null;
      _highlightTimer?.cancel();
      _historyAutoLoadSuppressTimer?.cancel();
      _highlightedMessageKey = null;
      _typeFilterLoadScheduled = false;
      _resetSearchState();
      _displayDataCache = null;
      return const EmptyChatState();
    }
    _syncOnBuild(thread);
    final displayData = _displayData;

    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.keyF, control: true):
            _OpenSearchIntent(),
        SingleActivator(LogicalKeyboardKey.keyF, meta: true):
            _OpenSearchIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _OpenSearchIntent: CallbackAction<_OpenSearchIntent>(
            onInvoke: (_) {
              _openSearch();
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Column(
            children: [
              ChatDetailHeader(
                thread: thread,
                controller: controller,
                onBack: widget.onBack,
                onSearch: _openSearch,
                onOpenInfo: _openThreadInfo,
              ),
              if (_searchOpen)
                ChatSearchBar(
                  controller: _searchController,
                  focusNode: _searchFocusNode,
                  resultCount: _searchResultKeys.length,
                  activeIndex: _activeSearchResult,
                  onPrevious: _searchResultKeys.isEmpty
                      ? null
                      : _goToPreviousSearchResult,
                  onNext: _searchResultKeys.isEmpty
                      ? null
                      : _goToNextSearchResult,
                  onClose: () => _closeSearch(),
                ),
              if (_hasMessageTypeFilter)
                ChatMessageTypeFilterBar(
                  filter: _messageTypeFilter,
                  resultCount: displayData.messages.length,
                  dateJumpBusy: _dateJumpBusy,
                  onPickDate: _pickDateInTypeBrowser,
                  onClear: () =>
                      _applyMessageTypeFilter(ChatMessageTypeFilter.all),
                ),
              if (status.messagesError != null)
                StatusBanner(
                  message: status.messagesError!,
                  tone: AppFeedbackTone.error,
                ),
              if (status.uploadStatus == LoadStatus.failed &&
                  status.uploadMessage != null)
                StatusBanner(
                  message: status.uploadMessage!,
                  tone: AppFeedbackTone.error,
                ),
              if (status.sendError != null)
                StatusBanner(
                  message: status.sendError!,
                  tone: AppFeedbackTone.error,
                ),
              Expanded(child: _buildMessages(displayData)),
              if (!_hasMessageTypeFilter)
                ChatComposer(
                  controller: controller,
                  draftController: _draftController,
                  replyTo: _replyTo,
                  currentUserId: currentUserId,
                  contactDirectory: senderProfiles,
                  onCancelReply: _clearReply,
                  onPickImage: _pickImage,
                  onPickVideo: _pickVideo,
                  onPickNote: _composeNote,
                  onSend: _sendDraft,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessages(ChatMessageDisplayData displayData) {
    return ChatMessageListView(
      displayData: displayData,
      messagesStatus: _status.messagesStatus,
      hasSourceMessages: _messages.isNotEmpty,
      hasMessageTypeFilter: _hasMessageTypeFilter,
      messageTypeFilter: _messageTypeFilter,
      loadingOlder: _loadingOlder,
      reachedHistoryStart: _reachedHistoryStart,
      currentUserId: _controller.currentUserId,
      senderProfiles: _senderProfiles,
      showSenderNames: _controller.selectedThread?.isGroup == true,
      showJumpToLatest: _showJumpToLatest,
      pendingNewMessages: _pendingNewMessages,
      itemScrollController: _itemScrollController,
      itemPositionsListener: _itemPositionsListener,
      onScrollToLatest: _scrollToLatest,
      onScheduleTypeFilterHistoryLoad: _scheduleTypeFilterHistoryLoad,
      readReceiptFor: _controller.readReceiptFor,
      isMessageHighlighted: _isMessageHighlighted,
      resolveNoteStrokes: _controller.resolveNoteStrokes,
      onReply: _startReply,
      onForward: _forwardMessage,
      onRevoke: _revokeMessage,
      onQuoteTap: _locateQuotedMessage,
      onNoteDraftReady: _sendEditedNoteDraft,
    );
  }

  ChatMessageDisplayData get _displayData {
    final messages = _messages;
    final firstKey = messages.isEmpty ? null : chatMessageKey(messages.first);
    final lastKey = messages.isEmpty ? null : chatMessageKey(messages.last);
    final cached = _displayDataCache;
    if (cached != null &&
        cached.matches(
          version: _messagesVersion,
          filter: _messageTypeFilter,
          sourceLength: messages.length,
          firstKey: firstKey,
          lastKey: lastKey,
        )) {
      return cached;
    }

    final data = ChatMessageDisplayData.build(
      version: _messagesVersion,
      source: messages,
      filter: _messageTypeFilter,
      initialUnreadCount: _initialUnreadCount,
      showUnreadSeparator: !_hasMessageTypeFilter && !_searchOpen,
    );
    _displayDataCache = data;
    return data;
  }

  bool get _hasMessageTypeFilter =>
      _messageTypeFilter != ChatMessageTypeFilter.all;

  // ---------------------------------------------------------------------------
  // 会话切换与新消息跟踪
  // ---------------------------------------------------------------------------

  void _syncOnBuild(ChatThread thread) {
    final threadKey = thread.session.storageKey;
    if (_activeThreadKey != threadKey) {
      _activeThreadKey = threadKey;
      _messageTypeFilter = ChatMessageTypeFilter.all;
      _initialUnreadCount = _controller.openedUnreadCountFor(thread.session);
      _displayDataCache = null;
      _tailKey = _currentTailKey();
      _reachedHistoryStart = false;
      _loadingOlder = false;
      _dateJumpBusy = false;
      _replyTo = null;
      _highlightTimer?.cancel();
      _historyAutoLoadSuppressTimer?.cancel();
      _highlightedMessageKey = null;
      _typeFilterLoadScheduled = false;
      _resetSearchState();
      _setPendingNewMessages(0, defer: true);
      _setJumpToLatestVisible(false, defer: true);
      _jumpToBottom();
      return;
    }

    final tail = _currentTailKey();
    if (tail == null || tail == _tailKey) return;
    final previousTail = _tailKey;
    _tailKey = tail;
    if (_isNearBottom()) {
      // reverse 列表会自动把最新消息保持在底部，无需滚动。
      _setPendingNewMessages(0, defer: true);
    } else {
      _setPendingNewMessages(
        _pendingNewMessages + _newMessagesAfter(previousTail),
        defer: true,
      );
      _setJumpToLatestVisible(true, defer: true);
    }
  }

  String? _currentTailKey() {
    final messages = _displayData.messages;
    if (messages.isEmpty) return null;
    return chatMessageKey(messages.last);
  }

  int _newMessagesAfter(String? tailKey) {
    if (tailKey == null) return 1;
    final data = _displayData;
    final index = data.displayedIndexByKey[tailKey];
    if (index == null) return 1;
    return math.max(0, data.messages.length - index - 1);
  }

  // ---------------------------------------------------------------------------
  // 滚动：自动加载历史 + 跳到最新
  // ---------------------------------------------------------------------------

  void _handleVisibleItemsChanged() {
    final data = _displayData;
    final awayFromBottom = data.messages.isNotEmpty && !_isNearBottom();
    _setJumpToLatestVisible(awayFromBottom);
    if (!awayFromBottom) _setPendingNewMessages(0);
    if (_hasMessageTypeFilter) {
      _scheduleTypeFilterHistoryLoad();
    }

    // reverse 列表中 builder index 越大越靠近历史开头。
    if (!_isHistoryAutoLoadSuppressed && _isNearHistoryStart(data)) {
      unawaited(_maybeLoadOlder());
    }
  }

  Future<void> _maybeLoadOlder() async {
    await _loadOlderBatch(
      count: _hasMessageTypeFilter ? XYConstants.maxChatHistoryPageSize : 50,
    );
  }

  void _scheduleTypeFilterHistoryLoad() {
    if (_typeFilterLoadScheduled || !_hasMessageTypeFilter) return;
    if (_loadingOlder || _reachedHistoryStart) return;
    if (_status.messagesStatus == LoadStatus.failed) return;
    final threadKey = _activeThreadKey;
    if (threadKey == null) return;
    final filter = _messageTypeFilter;
    _typeFilterLoadScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _typeFilterLoadScheduled = false;
      if (!mounted ||
          !_isActiveThread(threadKey) ||
          _messageTypeFilter != filter ||
          _loadingOlder ||
          _reachedHistoryStart ||
          _status.messagesStatus == LoadStatus.failed) {
        return;
      }
      if (!_shouldLoadMoreForTypeFilter(_displayData)) return;
      unawaited(
        _loadOlderBatch(
          quietController: true,
          count: XYConstants.maxChatHistoryPageSize,
        ),
      );
    });
  }

  bool _shouldLoadMoreForTypeFilter(ChatMessageDisplayData data) {
    if (!_hasMessageTypeFilter || _messages.isEmpty) return false;
    if (data.messages.length < _typeFilterMinimumResults) return true;
    return data.messages.isNotEmpty &&
        _areAllItemsVisible(
          _itemPositionsListener.itemPositions.value,
          data.items.length,
        );
  }

  Future<bool> _loadOlderBatch({
    bool showLoading = true,
    bool quietController = false,
    int count = 50,
  }) async {
    final result = await _loadOlderBatchResult(
      showLoading: showLoading,
      quietController: quietController,
      count: count,
    );
    return result.changed;
  }

  Future<OlderMessagesLoadResult> _loadOlderBatchResult({
    bool showLoading = true,
    bool quietController = false,
    int count = 50,
  }) async {
    final threadKey = _activeThreadKey;
    if (threadKey == null) return OlderMessagesLoadResult.none;
    if (_loadingOlder || _reachedHistoryStart) {
      return OlderMessagesLoadResult.none;
    }
    final messages = _messages;
    if (messages.isEmpty) return OlderMessagesLoadResult.none;

    if (showLoading) {
      setState(() => _loadingOlder = true);
    } else {
      _loadingOlder = true;
    }
    late final OlderMessagesLoadResult result;
    try {
      result = await _controller.loadOlderMessages(
        quiet: quietController,
        count: count,
      );
    } finally {
      if (!mounted) {
        _loadingOlder = false;
      } else if (_isActiveThread(threadKey)) {
        if (showLoading) {
          setState(() => _loadingOlder = false);
        } else {
          _loadingOlder = false;
        }
      }
    }
    if (!mounted || !_isActiveThread(threadKey)) {
      return OlderMessagesLoadResult.none;
    }

    if (result.reachedHistoryStart) {
      setState(() => _reachedHistoryStart = true);
    } else if (result.changed &&
        _searchOpen &&
        _searchController.text.trim().isNotEmpty) {
      _rebuildSearchResults();
    }
    return result;
  }

  void _scrollToLatest() {
    _setJumpToLatestVisible(false);
    _setPendingNewMessages(0);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_itemScrollController.isAttached) return;
      if (!_isBuilderIndexNearViewport(0)) {
        _itemScrollController.jumpTo(index: 0, alignment: 0);
        return;
      }
      _itemScrollController.scrollTo(
        index: 0,
        alignment: 0,
        duration: AppDurations.slow,
        curve: Curves.easeOut,
      );
    });
  }

  void _jumpToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_itemScrollController.isAttached) return;
      _itemScrollController.jumpTo(index: 0, alignment: 0);
    });
  }

  bool _isNearBottom() {
    final positions = _itemPositionsListener.itemPositions.value;
    if (positions.isEmpty) return true;
    return positions.any(
      (position) => position.index <= 1 && position.itemTrailingEdge > 0,
    );
  }

  bool _isNearHistoryStart(ChatMessageDisplayData data) {
    final positions = _itemPositionsListener.itemPositions.value;
    if (positions.isEmpty || data.items.isEmpty) return false;
    if (_areAllItemsVisible(positions, data.items.length)) return false;
    final lastIndexes = math.min(4, data.items.length);
    final threshold = data.items.length - lastIndexes;
    return positions.any((position) => position.index >= threshold);
  }

  bool _areAllItemsVisible(Iterable<ItemPosition> positions, int itemCount) {
    if (itemCount <= 0) return false;
    final visibleIndexes = <int>{};
    for (final position in positions) {
      if (position.itemLeadingEdge < 1 && position.itemTrailingEdge > 0) {
        visibleIndexes.add(position.index);
      }
    }
    return visibleIndexes.length >= itemCount;
  }

  bool get _isHistoryAutoLoadSuppressed =>
      _historyAutoLoadSuppressTimer?.isActive == true;

  void _suppressHistoryAutoLoadFor(Duration duration) {
    _historyAutoLoadSuppressTimer?.cancel();
    _historyAutoLoadSuppressTimer = Timer(duration, () {});
  }

  void _setJumpToLatestVisible(bool visible, {bool defer = false}) {
    if (_showJumpToLatest == visible) return;
    if (!mounted) {
      _showJumpToLatest = visible;
      return;
    }
    if (defer) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _showJumpToLatest == visible) return;
        setState(() => _showJumpToLatest = visible);
      });
      return;
    }
    setState(() => _showJumpToLatest = visible);
  }

  void _setPendingNewMessages(int count, {bool defer = false}) {
    final value = math.max(0, count);
    if (_pendingNewMessages == value) return;
    if (!mounted) {
      _pendingNewMessages = value;
      return;
    }
    if (defer) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _pendingNewMessages == value) return;
        setState(() => _pendingNewMessages = value);
      });
      return;
    }
    setState(() => _pendingNewMessages = value);
  }

  // ---------------------------------------------------------------------------
  // 聊天内搜索
  // ---------------------------------------------------------------------------

  KeyEventResult _handleSearchKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (!_searchOpen) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      _closeSearch();
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter) {
      if (HardwareKeyboard.instance.isShiftPressed) {
        _goToPreviousSearchResult();
      } else {
        _goToNextSearchResult();
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _openSearch() {
    if (!_searchOpen) {
      _rebuildSearchResults();
      setState(() => _searchOpen = true);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _searchFocusNode.requestFocus();
      _searchController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _searchController.text.length,
      );
    });
  }

  void _closeSearch({bool resetQuery = true}) {
    _searchFocusNode.unfocus();
    if (resetQuery) _clearSearchControllerSilently();
    if (!mounted) {
      _resetSearchState(resetQuery: false);
      return;
    }
    setState(() {
      _searchOpen = false;
      _searchResultKeys = const [];
      _activeSearchResult = -1;
    });
  }

  void _resetSearchState({bool resetQuery = true}) {
    _searchOpen = false;
    _searchResultKeys = const [];
    _activeSearchResult = -1;
    _searchFocusNode.unfocus();
    if (resetQuery) _clearSearchControllerSilently();
  }

  void _clearSearchControllerSilently() {
    if (_searchController.text.isEmpty) return;
    _searchController.removeListener(_handleSearchQueryChanged);
    _searchController.clear();
    _searchController.addListener(_handleSearchQueryChanged);
  }

  void _handleSearchQueryChanged() {
    _rebuildSearchResults(revealActive: true);
    _scheduleCachedSearch();
  }

  void _rebuildSearchResults({bool revealActive = false}) {
    final results = _searchMatches();
    final previousKey =
        _activeSearchResult >= 0 &&
            _activeSearchResult < _searchResultKeys.length
        ? _searchResultKeys[_activeSearchResult]
        : null;
    var activeIndex = previousKey == null ? -1 : results.indexOf(previousKey);
    if (activeIndex < 0 && results.isNotEmpty) activeIndex = 0;

    if (mounted) {
      setState(() {
        _searchResultKeys = results;
        _activeSearchResult = activeIndex;
      });
    } else {
      _searchResultKeys = results;
      _activeSearchResult = activeIndex;
    }

    if (revealActive && activeIndex >= 0) {
      _revealSearchResult(activeIndex);
    }
  }

  List<String> _searchMatches() {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return const [];
    return [
      for (final message in _displayData.messages)
        if (_searchableMessageText(message).contains(query))
          chatMessageKey(message),
    ];
  }

  void _scheduleCachedSearch() {
    _cacheSearchTimer?.cancel();
    final query = _searchController.text.trim();
    if (!_searchOpen || query.isEmpty) return;
    _cacheSearchTimer = Timer(const Duration(milliseconds: 220), () {
      unawaited(_mergeCachedSearchResults(query));
    });
  }

  Future<void> _mergeCachedSearchResults(String query) async {
    final threadKey = _activeThreadKey;
    if (threadKey == null) return;
    final found = await _controller.searchCachedMessages(
      query: query,
      payloadTypes: _payloadTypesForCurrentFilter(),
    );
    if (!mounted ||
        !_isActiveThread(threadKey) ||
        found.isEmpty ||
        _searchController.text.trim() != query) {
      return;
    }
    _rebuildSearchResults(revealActive: false);
  }

  String _searchableMessageText(ChatMessage message) {
    final payload = message.payload;
    final parts = <String>[
      payload.text,
      payload.raw,
      message.content,
      message.quotedMessage?.payload.text ?? '',
    ];
    return parts.join('\n').toLowerCase();
  }

  void _goToNextSearchResult() {
    if (_searchResultKeys.isEmpty) return;
    final next = _activeSearchResult < 0
        ? 0
        : (_activeSearchResult + 1) % _searchResultKeys.length;
    setState(() => _activeSearchResult = next);
    _revealSearchResult(next);
  }

  void _goToPreviousSearchResult() {
    if (_searchResultKeys.isEmpty) return;
    final previous = _activeSearchResult <= 0
        ? _searchResultKeys.length - 1
        : _activeSearchResult - 1;
    setState(() => _activeSearchResult = previous);
    _revealSearchResult(previous);
  }

  void _revealSearchResult(int resultIndex) {
    if (resultIndex < 0 || resultIndex >= _searchResultKeys.length) return;
    final targetKey = _searchResultKeys[resultIndex];
    if (!_displayData.builderIndexByKey.containsKey(targetKey)) return;
    _revealMessage(targetKey);
  }

  bool _isMessageHighlighted(String messageKey) {
    if (_highlightedMessageKey == messageKey) return true;
    if (!_searchOpen ||
        _activeSearchResult < 0 ||
        _activeSearchResult >= _searchResultKeys.length) {
      return false;
    }
    return _searchResultKeys[_activeSearchResult] == messageKey;
  }

  // ---------------------------------------------------------------------------
  // 消息定位（搜索结果 / 引用跳转）
  // ---------------------------------------------------------------------------

  void _locateQuotedMessage(ChatMessageQuote quote) {
    final targetIndex = _messages.indexWhere(
      (message) => message.msgId > 0 && message.msgId == quote.msgId,
    );
    if (targetIndex < 0) {
      AppFeedback.info(
        context,
        '原消息不在当前聊天记录中',
        duration: const Duration(milliseconds: 1500),
      );
      return;
    }

    final target = _messages[targetIndex];
    final targetKey = chatMessageKey(target);
    if (_hasMessageTypeFilter && !_messageTypeFilter.accepts(target)) {
      _applyMessageTypeFilter(ChatMessageTypeFilter.all, jumpToBottom: false);
    }
    if (!_displayData.builderIndexByKey.containsKey(targetKey)) {
      AppFeedback.info(
        context,
        '原消息不在当前聊天记录中',
        duration: const Duration(milliseconds: 1500),
      );
      return;
    }
    _highlightMessage(targetKey);
    _revealMessage(targetKey);
  }

  void _openThreadInfo() {
    showChatInfoSheet(
      context: context,
      controller: _controller,
      groupManagementController: ref.read(groupManagementControllerProvider),
      reachedHistoryStart: _reachedHistoryStart,
      onLoadOlder: _loadOlderBatchResult,
      onRevealMessage: _revealMessageFromInfo,
      onBrowseMessageType: _browseMessageTypeFromInfo,
    );
  }

  void _browseMessageTypeFromInfo(ChatMessageTypeFilter filter) {
    _applyMessageTypeFilter(filter);
  }

  Future<void> _pickDateInTypeBrowser() async {
    final picked = await showChineseDatePicker(
      context: context,
      initialDate: _clampPickerDate(_initialDateForTypeBrowser()),
      firstDate: DateTime(2016),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked == null) return;
    await _revealDateInCurrentType(picked);
  }

  DateTime _initialDateForTypeBrowser() {
    final displayedMessages = _displayData.messages;
    final message = displayedMessages.isNotEmpty
        ? displayedMessages.last
        : _messages.lastOrNull;
    return message?.createdAt ?? DateTime.now();
  }

  DateTime _clampPickerDate(DateTime date) {
    final min = DateTime(2016);
    final max = DateTime.now().add(const Duration(days: 1));
    if (date.isBefore(min)) return min;
    if (date.isAfter(max)) return max;
    return date;
  }

  Future<void> _revealDateInCurrentType(DateTime date) async {
    if (_dateJumpBusy) return;
    final threadKey = _activeThreadKey;
    if (threadKey == null) return;
    setState(() => _dateJumpBusy = true);

    ChatMessage? target;
    var exactMatch = false;
    try {
      target = firstMessageOnDate(_messages, date, _messageTypeFilter);
      exactMatch = target != null;
      target ??= await _controller.findCachedMessageOnDate(
        date: date,
        payloadTypes: _payloadTypesForCurrentFilter(),
      );
      if (!mounted || !_isActiveThread(threadKey)) return;
      exactMatch = exactMatch || target != null;
      while (mounted) {
        if (!_isActiveThread(threadKey)) return;
        if (target != null) break;
        if (!shouldLoadOlderForDate(
          _messages,
          date,
          reachedHistoryStart: _reachedHistoryStart,
        )) {
          break;
        }
        final loaded = await _loadOlderBatch(
          showLoading: false,
          quietController: true,
          count: XYConstants.maxChatHistoryPageSize,
        );
        if (!mounted || !_isActiveThread(threadKey)) return;
        if (!loaded) break;
        target = firstMessageOnDate(_messages, date, _messageTypeFilter);
        exactMatch = target != null;
      }
      target ??= nearestMessageToDate(_messages, date, _messageTypeFilter);
      target ??= await _controller.findNearestCachedMessageToDate(
        date: date,
        payloadTypes: _payloadTypesForCurrentFilter(),
      );
      if (!mounted || !_isActiveThread(threadKey)) return;
    } finally {
      if (mounted && _isActiveThread(threadKey)) {
        setState(() => _dateJumpBusy = false);
      } else {
        _dateJumpBusy = false;
      }
    }

    if (!mounted) return;
    if (target == null) {
      AppFeedback.info(
        context,
        '这一天没有${_messageTypeFilter.emptyLabel}',
        duration: const Duration(milliseconds: 1500),
      );
      return;
    }

    final targetKey = chatMessageKey(target);
    if (!_displayData.builderIndexByKey.containsKey(targetKey)) return;
    if (!exactMatch) {
      _showNearestDateFeedback(date, target);
    }
    _highlightMessage(targetKey);
    _revealMessage(targetKey);
  }

  Set<ChatMessagePayloadType>? _payloadTypesForCurrentFilter() {
    return switch (_messageTypeFilter) {
      ChatMessageTypeFilter.all => null,
      ChatMessageTypeFilter.text => {ChatMessagePayloadType.text},
      ChatMessageTypeFilter.image => {ChatMessagePayloadType.image},
      ChatMessageTypeFilter.video => {ChatMessagePayloadType.video},
      ChatMessageTypeFilter.note => {ChatMessagePayloadType.note},
      ChatMessageTypeFilter.file => {ChatMessagePayloadType.file},
      ChatMessageTypeFilter.audio => {ChatMessagePayloadType.audio},
    };
  }

  void _showNearestDateFeedback(DateTime requestedDate, ChatMessage target) {
    final targetDate = target.createdAt;
    if (targetDate == null) return;
    AppFeedback.info(
      context,
      '${_dateText(requestedDate)} 没有${_messageTypeFilter.emptyLabel}，已定位到 ${_dateText(targetDate)} 附近消息',
      duration: const Duration(milliseconds: 1800),
    );
  }

  void _revealMessageFromInfo(ChatMessage message) {
    final targetKey = chatMessageKey(message);
    final targetIndex = _messages.indexWhere(
      (item) => chatMessageKey(item) == targetKey,
    );
    if (targetIndex < 0) {
      AppFeedback.info(
        context,
        '消息不在当前聊天记录中',
        duration: const Duration(milliseconds: 1500),
      );
      return;
    }
    if (_hasMessageTypeFilter) {
      _applyMessageTypeFilter(ChatMessageTypeFilter.all, jumpToBottom: false);
    }
    if (!_displayData.builderIndexByKey.containsKey(targetKey)) return;
    _highlightMessage(targetKey);
    _revealMessage(targetKey);
  }

  void _applyMessageTypeFilter(
    ChatMessageTypeFilter filter, {
    bool jumpToBottom = true,
  }) {
    if (_messageTypeFilter == filter) {
      if (jumpToBottom) _jumpToBottom();
      return;
    }
    _highlightTimer?.cancel();
    _searchFocusNode.unfocus();
    _clearSearchControllerSilently();
    setState(() {
      _messageTypeFilter = filter;
      _searchOpen = false;
      _searchResultKeys = const [];
      _activeSearchResult = -1;
      _highlightedMessageKey = null;
      _replyTo = null;
      _dateJumpBusy = false;
      _displayDataCache = null;
      _typeFilterLoadScheduled = false;
      _tailKey = _currentTailKey();
      _pendingNewMessages = 0;
      _showJumpToLatest = false;
    });
    if (jumpToBottom) _jumpToBottom();
    if (filter != ChatMessageTypeFilter.all) {
      _scheduleTypeFilterHistoryLoad();
    }
  }

  void _highlightMessage(String messageKey) {
    _highlightTimer?.cancel();
    setState(() => _highlightedMessageKey = messageKey);
    _highlightTimer = Timer(const Duration(milliseconds: 1800), () {
      if (!mounted || _highlightedMessageKey != messageKey) return;
      setState(() => _highlightedMessageKey = null);
    });
  }

  void _revealMessage(String messageKey) {
    final threadKey = _activeThreadKey;
    if (threadKey == null) return;
    _scheduleMessageReveal(messageKey, threadKey: threadKey, attempt: 0);
  }

  void _scheduleMessageReveal(
    String messageKey, {
    required String threadKey,
    required int attempt,
  }) {
    _suppressHistoryAutoLoadFor(_messageRevealSuppression);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        _revealMessageAfterFrame(
          messageKey,
          threadKey: threadKey,
          attempt: attempt,
        ),
      );
    });
  }

  Future<void> _revealMessageAfterFrame(
    String messageKey, {
    required String threadKey,
    required int attempt,
  }) async {
    if (!mounted ||
        !_isActiveThread(threadKey) ||
        !_itemScrollController.isAttached) {
      return;
    }
    final targetIndex = _displayData.builderIndexByKey[messageKey];
    if (targetIndex == null) return;

    if (_isBuilderIndexNearViewport(targetIndex)) {
      await _itemScrollController.scrollTo(
        index: targetIndex,
        alignment: _messageRevealAlignment,
        duration: attempt == 0
            ? const Duration(milliseconds: 220)
            : const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
      );
    } else {
      _itemScrollController.jumpTo(
        index: targetIndex,
        alignment: _messageRevealAlignment,
      );
    }

    if (!mounted || !_isActiveThread(threadKey)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_isActiveThread(threadKey) ||
          !_itemScrollController.isAttached) {
        return;
      }
      final updatedIndex = _displayData.builderIndexByKey[messageKey];
      if (updatedIndex == null || _isBuilderIndexVisible(updatedIndex)) return;
      if (attempt >= 3) return;
      _scheduleMessageReveal(
        messageKey,
        threadKey: threadKey,
        attempt: attempt + 1,
      );
    });
  }

  bool _isActiveThread(String threadKey) {
    return _activeThreadKey == threadKey &&
        _controller.selectedThread?.session.storageKey == threadKey;
  }

  bool _isBuilderIndexNearViewport(int targetIndex) {
    final positions = _itemPositionsListener.itemPositions.value;
    if (positions.isEmpty) return false;
    var nearestDistance = 1 << 30;
    for (final position in positions) {
      final distance = (position.index - targetIndex).abs();
      if (distance < nearestDistance) nearestDistance = distance;
    }
    return nearestDistance <= 8;
  }

  bool _isBuilderIndexVisible(int targetIndex) {
    final positions = _itemPositionsListener.itemPositions.value;
    return positions.any(
      (position) =>
          position.index == targetIndex &&
          position.itemLeadingEdge < 1 &&
          position.itemTrailingEdge > 0,
    );
  }

  String _dateText(DateTime date) {
    return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  }

  // ---------------------------------------------------------------------------
  // 发送 / 回复 / 图片
  // ---------------------------------------------------------------------------

  Future<void> _pickImage() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: true,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;

    var sentAny = false;
    var skippedCount = 0;
    for (final file in result.files) {
      final bytes = file.bytes;
      if (bytes == null) {
        skippedCount += 1;
        continue;
      }
      final size = await _readImageSize(bytes);
      if (!mounted) return;
      final success = await _controller.sendImageMessage(
        fileName: file.name,
        bytes: bytes,
        width: size.width,
        height: size.height,
      );
      if (!success) break;
      sentAny = true;
    }
    if (!mounted) return;
    if (skippedCount > 0) {
      final message = skippedCount == result.files.length
          ? '当前平台未返回图片内容'
          : '部分图片无法读取，已跳过';
      AppFeedback.info(context, message);
    }
    if (sentAny) _scrollToLatest();
  }

  Future<void> _pickVideo() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.video,
      withData: kIsWeb,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.single;
    final bytes = file.bytes;
    final path = file.path;
    final localPath = path?.trim();
    if (localPath == null || localPath.isEmpty) {
      if (!mounted) return;
      AppFeedback.error(context, '当前平台未返回视频路径，无法生成缩略图');
      return;
    }
    GeneratedVideoThumbnail thumbnail;
    try {
      thumbnail = await _videoThumbnailGenerator.generate(
        localPath,
        sourceFileName: file.name,
      );
    } on VideoThumbnailException catch (error) {
      if (!mounted) return;
      AppFeedback.error(context, error.message);
      return;
    }
    if (!mounted) return;
    final success = await _controller.sendVideoMessage(
      fileName: file.name,
      path: localPath,
      bytes: bytes,
      thumbnail: thumbnail,
    );
    if (success) _scrollToLatest();
  }

  Future<void> _composeNote() async {
    final draft = await showNoteEditorRoute(context);
    if (draft == null) return;
    if (!mounted) return;
    await _sendEditedNoteDraft(draft);
  }

  Future<bool> _sendEditedNoteDraft(NoteMessageDraft draft) async {
    final success = await _controller.sendNoteMessage(draft: draft);
    if (success) _scrollToLatest();
    return success;
  }

  Future<_ImageSize> _readImageSize(List<int> bytes) async {
    ui.Codec? codec;
    ui.FrameInfo? frame;
    try {
      codec = await ui.instantiateImageCodec(Uint8List.fromList(bytes));
      frame = await codec.getNextFrame();
      return _ImageSize(frame.image.width, frame.image.height);
    } catch (_) {
      return const _ImageSize(0, 0);
    } finally {
      frame?.image.dispose();
      codec?.dispose();
    }
  }

  Future<void> _sendDraft() async {
    final quote = _replyTo == null
        ? null
        : ChatMessageQuote.fromMessage(_replyTo!).encode();
    final success = await _controller.sendTextMessage(
      _draftController.text,
      quote: quote,
    );
    if (!success) return;
    _draftController.clear();
    _clearReply();
    _scrollToLatest();
  }

  Future<void> _revokeMessage(ChatMessage message) async {
    final success = await _controller.revokeMessage(message);
    if (!mounted) return;
    if (success) {
      if (_replyTo != null &&
          chatMessageKey(_replyTo!) == chatMessageKey(message)) {
        _clearReply();
      }
      AppFeedback.success(
        context,
        '消息已撤回',
        duration: const Duration(milliseconds: 1400),
      );
      return;
    }
    AppFeedback.error(
      context,
      _status.messagesError ?? '撤回失败',
      duration: const Duration(milliseconds: 1800),
    );
  }

  Future<void> _forwardMessage(ChatMessage message) async {
    final targets = await showMessageForwardSheet(
      context: context,
      controller: _controller,
    );
    if (!mounted || targets == null || targets.isEmpty) return;

    final success = await _controller.forwardMessages([message], targets);
    if (!mounted) return;
    if (success) {
      AppFeedback.success(
        context,
        targets.length == 1 ? '消息已转发' : '消息已转发到 ${targets.length} 个会话',
        duration: const Duration(milliseconds: 1500),
      );
      final selected = _controller.selectedThread;
      if (selected != null &&
          targets.any((target) => target.session == selected.session)) {
        _scrollToLatest();
      }
      return;
    }
    AppFeedback.error(
      context,
      _status.sendError ?? '转发失败',
      duration: const Duration(milliseconds: 2200),
    );
  }

  void _startReply(ChatMessage message) {
    setState(() => _replyTo = message);
  }

  void _clearReply() {
    if (_replyTo == null) return;
    setState(() => _replyTo = null);
  }
}

class _ImageSize {
  const _ImageSize(this.width, this.height);

  final int width;
  final int height;
}
