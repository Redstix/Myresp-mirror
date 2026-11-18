import 'package:flutter/foundation.dart';

import '../core/auth_session.dart';
import '../core/xy_exception.dart';
import '../data/models.dart';
import '../data/session_store.dart';
import '../data/user_token_client.dart';

enum AuthStatus { restoring, signedOut, signingIn, signedIn, failed }

/// [AuthController] 依赖、但归协调器 [AppController] 的会话生命周期原语。
///
/// 认证域负责账号/JWT 与认证状态机；而「重置各领域 + 绑定仓库 + 启停实时 +
/// 载入启动数据」这套跨控制器编排归协调器，认证域只通过本接口按既有时序调用。
abstract interface class AuthHost {
  /// 准备新会话：停轮询、重置启动/会话/联系人域、用工厂创建并绑定新仓库。
  void prepareNewSession(AuthSession session);

  /// 启动实时推送连接。
  void startRealtime(AuthSession session);

  /// 解绑当前仓库（认证失败回滚用）。
  void unbindRepository();

  /// 拆除当前会话：停轮询、解绑仓库、重置启动/会话/联系人域（登出用）。
  void tearDownSession();

  /// 载入启动数据。
  Future<void> loadBootstrap();

  /// 当前登录用户 id（用于 switchAccount 去重）。
  int get currentUserId;
}

/// 认证领域的聚焦控制器：会话恢复、多种登录入口、账号切换、登出与多账号列表，
/// 以及认证状态机（status + error）。跨控制器的会话编排经 [AuthHost] 委托。
class AuthController extends ChangeNotifier {
  AuthController({
    required SessionStore sessionStore,
    required UserTokenClient userTokenClient,
    required bool ownsUserTokenClient,
    required AuthHost host,
  }) : _sessionStore = sessionStore,
       _userTokenClient = userTokenClient,
       _ownsUserTokenClient = ownsUserTokenClient,
       _host = host;

  final SessionStore _sessionStore;
  final UserTokenClient _userTokenClient;
  final bool _ownsUserTokenClient;
  final AuthHost _host;

  AuthStatus authStatus = AuthStatus.restoring;
  String? authError;
  List<SavedAccount> savedAccounts = const [];

  bool get isSignedIn => authStatus == AuthStatus.signedIn;

  Future<void> refreshSavedAccounts() async {
    savedAccounts = await _sessionStore.loadAccounts();
    notifyListeners();
  }

  Future<void> restoreSession() async {
    authStatus = AuthStatus.restoring;
    notifyListeners();
    savedAccounts = await _sessionStore.loadAccounts();
    final jwt = await _sessionStore.loadJwt();
    if (jwt == null) {
      authStatus = AuthStatus.signedOut;
      notifyListeners();
      return;
    }
    await signIn(jwt, persist: false);
  }

  Future<void> signIn(String jwt, {bool persist = true}) async {
    final preserveCurrent = isSignedIn;
    authStatus = preserveCurrent ? AuthStatus.restoring : AuthStatus.signingIn;
    authError = null;
    notifyListeners();

    try {
      await _openJwtSession(jwt, persist: persist);
    } on AuthSessionException catch (error) {
      _failAuth(error.message, preserveCurrent: preserveCurrent);
    } catch (error) {
      _failAuth(_messageFrom(error), preserveCurrent: preserveCurrent);
    }
  }

  Future<void> signInWithUserId(String userId, {bool persist = true}) async {
    final preserveCurrent = isSignedIn;
    authStatus = preserveCurrent ? AuthStatus.restoring : AuthStatus.signingIn;
    authError = null;
    notifyListeners();

    try {
      final jwt = await _userTokenClient.fetchJwt(userId);
      await _openJwtSession(jwt, persist: persist);
    } on AuthSessionException catch (error) {
      _failAuth(error.message, preserveCurrent: preserveCurrent);
    } catch (error) {
      _failAuth(_messageFrom(error), preserveCurrent: preserveCurrent);
    }
  }

  Future<void> signInWithAccount(String account, {bool persist = true}) async {
    final preserveCurrent = isSignedIn;
    authStatus = preserveCurrent ? AuthStatus.restoring : AuthStatus.signingIn;
    authError = null;
    notifyListeners();

    try {
      final jwt = await _userTokenClient.fetchJwtByAccount(account);
      await _openJwtSession(jwt, persist: persist);
    } on AuthSessionException catch (error) {
      _failAuth(error.message, preserveCurrent: preserveCurrent);
    } catch (error) {
      _failAuth(_messageFrom(error), preserveCurrent: preserveCurrent);
    }
  }

  Future<bool> switchAccount(int userId) async {
    final target = await _sessionStore.loadAccount(userId);
    if (target == null || target.jwt.trim().isEmpty) {
      authError = '账号不存在或登录信息已失效';
      notifyListeners();
      return false;
    }
    if (_host.currentUserId == target.userId) return true;

    authStatus = AuthStatus.restoring;
    authError = null;
    notifyListeners();

    try {
      await _openJwtSession(target.jwt, persist: true);
      return true;
    } on AuthSessionException catch (error) {
      _failAuth(error.message, preserveCurrent: true);
      return false;
    } catch (error) {
      _failAuth(_messageFrom(error), preserveCurrent: true);
      return false;
    }
  }

  Future<void> signOut() async {
    _host.tearDownSession();
    await _sessionStore.clearJwt();
    savedAccounts = await _sessionStore.loadAccounts();
    authStatus = AuthStatus.signedOut;
    notifyListeners();
  }

  /// 启动数据载入后更新当前账号资料（由 BootstrapController 经协调器回调触发）。
  Future<void> updateCurrentAccountProfile(UserInfo? user) async {
    if (user == null) return;
    await _sessionStore.updateCurrentAccountProfile(
      displayName: user.displayName,
      schoolName: user.schoolName,
      avatarUrl: user.avatar,
    );
    savedAccounts = await _sessionStore.loadAccounts();
  }

  Future<void> _openJwtSession(String jwt, {required bool persist}) async {
    final session = AuthSession.fromJwt(jwt);
    _host.prepareNewSession(session);
    if (persist) await _sessionStore.saveJwt(jwt);
    savedAccounts = await _sessionStore.loadAccounts();
    authStatus = AuthStatus.signedIn;
    authError = null;
    notifyListeners();
    _host.startRealtime(session);
    await _host.loadBootstrap();
  }

  void _failAuth(String message, {bool preserveCurrent = false}) {
    if (preserveCurrent) {
      authStatus = AuthStatus.signedIn;
      authError = message;
      notifyListeners();
      return;
    }
    _host.unbindRepository();
    authStatus = AuthStatus.failed;
    authError = message;
    notifyListeners();
  }

  String _messageFrom(Object error) {
    if (error is UserTokenException) return error.message;
    if (error is XYApiException) return error.toString();
    return error.toString();
  }

  @override
  void dispose() {
    if (_ownsUserTokenClient) _userTokenClient.close();
    super.dispose();
  }
}
