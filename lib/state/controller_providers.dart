import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_controller_provider.dart';
import 'auth_controller.dart';
import 'bootstrap_controller.dart';
import 'cache_controller.dart';
import 'contact_tools_controller.dart';
import 'group_management_controller.dart';

/// 聚焦子控制器的 provider 图：从协调器 [AppController] 取回各子控制器实例。
///
/// 实例在协调器生命周期内稳定不变，故用 `ref.read` 取回；UI 通过
/// `ListenableBuilder` 或 `ref.watch(...).select` 控制重建粒度（见 Phase 4）。
/// 协调器在每个子控制器变更时会自行转发通知，故监听协调器的旧 UI 仍可正常重建。
final authControllerProvider = Provider<AuthController>((ref) {
  return ref.read(appControllerProvider).auth;
});

final bootstrapControllerProvider = Provider<BootstrapController>((ref) {
  return ref.read(appControllerProvider).bootstrap;
});

final cacheControllerProvider = Provider<CacheController>((ref) {
  return ref.read(appControllerProvider).cache;
});

final contactToolsControllerProvider = Provider<ContactToolsController>((ref) {
  return ref.read(appControllerProvider).contactTools;
});

final groupManagementControllerProvider = Provider<GroupManagementController>((
  ref,
) {
  return ref.read(appControllerProvider).groupManagement;
});
