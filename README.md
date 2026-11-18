# 响应（my_resp）

使用前请阅读[使用警示](NOTICE.md)。

“响应”是一个跨平台 Flutter 聊天客户端，用于兼容 XY 聊天后端。应用直接访问现有 XY 服务，不包含第一方服务端。

项目目前覆盖 Android、iOS、Web、Windows、Linux 和 macOS。界面文本以中文为主，并针对手机、平板和桌面窗口提供自适应布局。

> 后端变化可能导致功能失效。请仅在拥有合法账号和授权的情况下使用，不要提交或分享真实 JWT、聊天数据及其他个人信息。

## 当前能力

### 认证与账号

- 支持账号名、用户 ID 和直接粘贴 JWT 三种登录方式。
- 从 JWT 中解析用户 ID（`uid`）与设备 ID（`did`）。
- 支持保存、切换和移除多个账号，并按账号隔离会话选择与本地缓存。
- 支持从本地聊天记录备份恢复账号；备份不包含 JWT，恢复账号仍以普通账号界面打开。

### 会话与联系人

- 联系人、群组、最近会话和未读消息合并展示。
- 会话搜索以及群聊、联系人、置顶会话筛选。
- 好友搜索、好友申请处理，以及从本地联系人或全局用户搜索中选择成员创建多人群聊。
- 会话置顶、消息免打扰与群成员信息查看。
- 支持修改群名称、添加或移除成员、退出群聊，以及群主解散群聊。

### 消息

- 展示文本、图片、视频、语音、文件、手写便签和未知类型消息。
- 发送文本、图片、视频和手写便签，支持附件上传进度。
- 支持引用回复、消息转发、本人消息撤回和文本复制。
- 支持单聊与群聊已读回执、未读分隔和消息聚类展示。
- 支持历史分页、日期跳转、本地搜索以及按图片、视频、文件等类型浏览。

### 实时与离线

- Native / Desktop 平台通过自定义二进制 TCP 协议接收实时事件。
- 所有平台保留约 20 秒轮询刷新，作为实时连接的补充与 Web 端兜底。
- Drift / SQLite 缓存启动数据、消息与会话连续性状态，启动时优先展示缓存再刷新网络数据。
- 支持按会话或账号清理缓存，以及批量缓存全部会话的消息元数据。
- 支持将聊天记录、联系人、群组和会话快照导出为 `.respbackup`，并在其他安装中重新导入。

### 媒体与界面

- 图片画廊预览、缩放、复制链接与保存。
- 视频预览和桌面端传输控制，语音消息播放。
- 兼容 XY 笔迹格式的手写便签编辑、缩放和预览。
- Material 3 动态配色、亮色/暗色主题以及基于 WCAG 对比度的语义色调整。
- 手机单栏、平板导航栏、桌面三栏工作台布局。

## 平台差异

| 能力 | Android / iOS / Desktop | Web |
| --- | --- | --- |
| 已签名 HTTP API | 直连 XY API | 通过项目配置的 HTTPS 代理 |
| TCP 实时推送 | 支持 | 不支持，使用轮询 |
| Drift 本地缓存 | SQLite | SQLite WASM + Web Worker |
| 文件上传 | 优先使用文件路径，必要时使用字节 | 使用浏览器提供的字节 |

Web 构建依赖仓库中的 `web/sqlite3.wasm` 与 `web/drift_worker.js`。Web API 代理、Token 服务和 XY 服务的可用性都会影响登录与消息功能。

## 技术栈

- Flutter / Dart（SDK 约束见 `pubspec.yaml`）
- Riverpod + `ChangeNotifier`
- `http` + XY v1 自定义签名
- Drift / SQLite / SQLite WASM
- `dart:io` Socket 自定义 TCP 推送协议
- `media_kit`、`video_player`、`audioplayers`
- `cached_network_image`、`flutter_cache_manager`

## 项目结构

项目遵循 `ui → state → data → core` 的单向依赖：

```text
lib/
├── core/       JWT 会话、签名、请求头、协议常量、日志和平台服务
├── data/       API client、领域模型、Repository、本地缓存与实时协议
├── state/      认证、启动数据、会话、缓存、联系人和实时协调器
├── ui/         页面、聊天组件、媒体预览、便签画布、主题与通用组件
└── main.dart   应用初始化、主题和认证入口

test/
├── core/       JWT、签名及平台服务测试
├── data/       API、Repository、缓存、协议与模型测试
├── state/      控制器、异步选择隔离和实时事件测试
└── ui/         主题、组件及交互测试
```

关键入口：

- `lib/main.dart`：初始化 Flutter、Riverpod、媒体库、动态主题和认证页面切换。
- `lib/state/app_controller.dart`：应用生命周期与跨领域协调器。
- `lib/state/conversation_controller_impl.dart`：消息加载、发送、搜索、已读和会话设置。
- `lib/data/chat_repository.dart`：消息、启动数据、联系人和便签 Repository 的组合门面。
- `lib/data/xy_api_client.dart`：XY HTTP 接口、签名请求与上传实现。
- `lib/data/local/app_database.dart`：Drift 表结构和迁移。
- `lib/data/realtime/`：微服务地址发现、TCP 帧协议、连接与事件解析。

更详细的编码约束见 `AGENTS.md`；面向 Claude Code 的现有说明保留在 `CLAUDE.md`。

## 环境准备

安装 Flutter stable，并确保其包含 `pubspec.yaml` 要求的 Dart SDK。然后安装依赖：

```bash
flutter pub get
```

检查可用设备：

```bash
flutter devices
```

## 运行

在默认设备运行：

```bash
flutter run
```

Web 代理和 Token 服务地址通过 Dart define 配置：

```bash
flutter run -d web-server \
  --dart-define=MY_RESP_WEB_API_BASE_URL=https://your-web-proxy.example \
  --dart-define=MY_RESP_TOKEN_ENDPOINT=https://your-token-service.example/api/tk/get
```

发布构建也需传入相同参数（例如 `flutter build web --release`）。未配置 Web 代理时，Web API 请求不会连接到代理服务；未配置 Token 服务时，账号名和用户 ID 登录不可用，但仍可粘贴有效 JWT 登录。请勿把私有地址或凭据提交到源码或构建参数示例中。

Web 调试：

```bash
flutter run -d web-server \
  --web-hostname 127.0.0.1 \
  --web-port 5174
```

调试构建默认启用应用日志。也可以通过 Dart define 显式控制：

```bash
flutter run --dart-define=MY_RESP_LOGS=true
```

登录页提供账号名、用户 ID 和 JWT 登录。账号名与用户 ID 登录依赖项目配置的 Token 服务；若该服务不可用，仍可使用有效 JWT 登录。

## 验证与构建

静态分析和完整测试：

```bash
flutter analyze
flutter test
```

运行单个测试文件或测试用例：

```bash
flutter test test/state/app_controller_selection_test.dart
flutter test --name "stale chat loads"
```

常用构建命令（桌面与 Apple 构建需在对应宿主系统执行）：

```bash
flutter build apk --debug
flutter build web --release
flutter build linux --release
flutter build windows --release
flutter build macos --release
flutter build ios --release --no-codesign
```

仅当推送 `v*` 发布 Tag（例如 `v1.0.0`）时，GitHub Actions 才会执行分析、测试和 Android、Linux、Windows、Web、macOS、iOS 构建。

## Drift 代码生成

修改 `lib/data/local/app_database.dart` 中的表、列或数据库声明后，必须重新生成并提交 `lib/data/local/app_database.g.dart`：

```bash
dart run build_runner build --delete-conflicting-outputs
dart format lib/data/local/app_database.dart
```

不要手动编辑 `app_database.g.dart`。

## 聊天记录备份与恢复

登录后可在“存储与缓存”中导出或导入聊天记录；没有可用 JWT 时，也可以在登录页选择“从备份恢复聊天记录”。

- 导出会保存当前账号的会话列表、联系人/群组快照、消息原始数据、媒体 URL、缓存完整性和上次选中会话。
- 若部分会话尚未完整缓存，可选择先执行“保存全部聊天记录”，或明确导出当前已有记录。
- 同一用户 ID 的备份会与本地记录合并，按消息键去重并保留较新的缓存数据；本机已有 JWT 不会被覆盖。
- 本机没有对应账号时，应用会创建一个服务端无效、仅用于打开本地数据的 JWT。界面与普通账号相同，但依赖认证的 API 请求会失败，直到重新取得真实 JWT。
- 图片、视频、语音、文件、头像和笔迹只保留原始 URL 或消息内联数据，不会把媒体文件本身打包进备份。

`.respbackup` 是带完整性校验的未加密 ZIP 文件，不包含 JWT 或 Cookie，但聊天内容本身仍属于敏感数据，请勿上传到不可信位置。

## 配置与协议约束

- API、文件服务、微服务、应用 ID 和协议兼容常量集中在 `lib/core/xy_constants.dart`。
- 账号名和用户 ID 登录使用的 Token 服务位于 `lib/data/user_token_client.dart`。
- Web API 地址通过编译平台自动切换到代理，Native 平台直接访问 XY API。
- XY v1 签名、公共请求头、发送 payload 和 TCP 帧格式需要与原客户端保持字节级兼容；没有协议证据和相应测试时不要随意修改。
- Native 实时实现依赖 `dart:io`，任何新增平台能力都应继续提供 Web stub 或条件导入。
- 当前 JWT 保存在 `SharedPreferences` 中，并不是硬件级安全存储；面向生产或敏感场景部署前应重新评估凭据存储策略。
- 聊天记录备份当前不加密；任何取得备份文件的人都可能读取其中的文本和媒体链接。

## 已知限制

- 项目没有第一方服务端，依赖的 XY API、微服务发现、文件服务、Token 服务和 Web 代理均可能独立失效。
- Web 平台没有 TCP 实时推送，消息更新延迟取决于轮询与手动刷新。
- XY 服务端或官方客户端升级后可能需要重新验证签名、请求体与推送协议。
- 自动化测试通过依赖注入和本地 fake 隔离网络，不能代替使用授权账号进行的真实端到端验证。
- 备份只保证恢复导出时已经保存到本地的数据；媒体链接的长期可用性仍取决于原文件服务。

## 开发约定

- 用户可见文案使用中文。
- 新 UI 优先复用 `lib/ui/theme/` 中的间距、圆角、颜色、动画和响应式断点。
- 保留构造器依赖注入与条件导入，避免破坏测试和 Web 编译。
- 提交信息采用 Conventional Commits，并使用中文描述，例如：

```text
feat(chat): 增加消息搜索过滤
fix(cache): 修复账号切换后的缓存隔离
refactor(ui): 拆分聊天详情组件
```
