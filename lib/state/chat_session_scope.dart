import '../data/chat_repository.dart';
import '../data/models.dart';

/// 会话作用域：聚合「当前账号仓库 + 当前选中线程 + 选择版本号」这一组
/// 共享内核，并把防陈旧加载守卫（[isCurrentSelection]）收口到一处。
///
/// 这是各聚焦控制器共享的最底层状态。它本身不发通知——由持有它的
/// [AppController] 在改写后统一 `notifyListeners`，与重构前行为一致。
class ChatSessionScope {
  ChatRepository? _repository;
  int _selectionVersion = 0;

  /// 当前选中的会话线程。
  ChatThread? selectedThread;

  /// 当前账号的仓库；账号未就绪时为 null。
  ChatRepository? get repository => _repository;

  /// 选择版本号；每次切换线程或替换仓库时自增，用于作废在途的陈旧异步结果。
  int get selectionVersion => _selectionVersion;

  /// 当前登录用户的 id（无会话时为 0）。
  int get currentUserId => _repository?.session.userId ?? 0;

  /// 开始选中线程：记录选中并自增版本，返回新版本号供守卫比对。
  int beginSelection(ChatThread thread) {
    selectedThread = thread;
    return ++_selectionVersion;
  }

  /// 是否仍处于发起异步操作时的同一选择（仓库就绪、版本未变、线程未变）。
  bool isCurrentSelection(SessionRef session, int version) {
    return _repository != null &&
        _selectionVersion == version &&
        selectedThread?.session == session;
  }

  /// 替换仓库（账号切换 / 登出）：自增版本以作废在途加载，并关闭旧仓库。
  void bindRepository(ChatRepository? repository) {
    _selectionVersion += 1;
    _repository?.close();
    _repository = repository;
  }

  /// 清空选中线程（账号切换 / 登出时）。
  void clearSelection() {
    selectedThread = null;
  }
}
