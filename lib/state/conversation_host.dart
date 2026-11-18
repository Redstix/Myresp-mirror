import '../data/chat_repository.dart';
import '../data/models.dart';

/// [ConversationControllerImpl] 需要、但仍由 [AppController] 拥有的跨领域能力。
///
/// 会话控制器只读取「当前选中的会话上下文」（仓库 / 选中线程 / 选择版本 / 当前
/// 用户），并通过本接口把对线程列表与联系人目录的修改交回宿主——这些状态在
/// Phase 3 抽出 BootstrapController 之前仍归 AppController 管。这样会话逻辑得以
/// 独立成类，又不必一次性搬动账号/启动/实时等其余职责。
abstract interface class ConversationHost {
  /// 当前账号的仓库；账号未就绪时为 null。
  ChatRepository? get repository;

  /// 当前选中的会话线程。
  ChatThread? get selectedThread;

  /// 选择版本号；每次切换线程或替换仓库时自增，用于防止陈旧异步结果污染。
  int get selectionVersion;

  /// 当前登录用户的 id（无会话时为 0）。
  int get currentUserId;

  /// 是否仍处于发起异步操作时的同一选择（仓库未变、版本未变、线程未变）。
  bool isCurrentSelection(SessionRef session, int selectionVersion);

  /// 启动数据是否已就绪（线程列表/联系人目录可用）。
  bool get hasBootstrap;

  /// 当前线程列表。
  List<ChatThread> get threads;

  /// 联系人目录（userId -> 资料）。
  Map<int, ContactProfile> get contactDirectory;

  /// 查询某会话对应的群信息。
  GroupInfo? groupFor(SessionRef session);

  /// 局部更新某个线程；[resort] 为 true 时按既有规则重排。
  void updateThread(
    SessionRef session,
    ChatThread Function(ChatThread thread) update, {
    required bool resort,
  });

  /// 回滚到给定的线程列表与选中线程（用于乐观更新失败时还原）。
  void restoreThreadState(List<ChatThread> threads, ChatThread? selected);

  /// 把解析到的联系人资料并入目录。
  void mergeContactProfiles(List<ContactProfile> profiles);
}
