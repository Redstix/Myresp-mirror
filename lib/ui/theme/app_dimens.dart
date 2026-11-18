/// 间距 token，统一基于 4pt 栅格，避免散落的魔法数字。
abstract final class AppSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// 圆角 token。
abstract final class AppRadii {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 22;

  /// 气泡主圆角。
  static const double bubble = 18;

  /// 气泡聚类内相接处的小圆角。
  static const double bubbleJoin = 6;

  /// 气泡聚类末端的「尾巴」圆角。
  static const double bubbleTail = 4;

  /// 胶囊 / 全圆角。
  static const double pill = 999;
}

/// 动效时长 token。
abstract final class AppDurations {
  static const Duration fast = Duration(milliseconds: 120);
  static const Duration normal = Duration(milliseconds: 180);
  static const Duration slow = Duration(milliseconds: 260);

  /// 强调用的脉冲 / 高亮停留时长。
  static const Duration emphasis = Duration(milliseconds: 1800);
}

/// 不透明度语义 token，收口散落的 `.withValues(alpha: 0.xx)` 魔法数。
///
/// 取值用「语义」而非「数值」命名，业务侧按含义选择，便于统一微调。
abstract final class AppOpacity {
  /// 禁用态前景（与 Material 规范一致）。
  static const double disabled = 0.38;

  /// 次要文字 / 元信息（时间戳、回执等）。
  static const double secondary = 0.62;

  /// 需要稍强存在感的次要前景（发送者名、强调标签）。
  static const double strong = 0.74;

  /// 提示态 / 占位文字。
  static const double hint = 0.54;

  /// 细描边 / 极弱分隔。
  static const double border = 0.12;

  /// 几乎不可见的底纹 / 背景着色。
  static const double faint = 0.08;

  /// 遮罩 / scrim。
  static const double scrim = 0.45;
}

/// 图标尺寸 token。
abstract final class AppIconSize {
  static const double xs = 14;
  static const double sm = 18;
  static const double md = 20;
  static const double lg = 24;
  static const double xl = 32;
}

/// 高度（elevation）token，配合 Material / Card 表达层级深度。
///
/// 用 M3 的「色调高度」表达层次，取代到处的硬编码阴影色。
abstract final class AppElevation {
  /// 与背景齐平。
  static const double level0 = 0;

  /// 轻微抬起（列表选中、输入条）。
  static const double level1 = 1;

  /// 卡片 / 悬浮工具条。
  static const double level2 = 3;

  /// 浮动按钮 / 浮层。
  static const double level3 = 6;

  /// 对话框 / 抽屉。
  static const double level4 = 8;
}

/// 窗口尺寸类——对齐 Material 3 自适应断点，驱动「手机 / 平板 / 桌面」分流。
enum WindowSizeClass {
  /// < 600：手机竖屏，单栏（列表↔聊天切换）。
  compact,

  /// 600–839：大屏手机 / 小平板，单栏 + 紧凑导航栏。
  medium,

  /// 840–1239：平板横屏 / 小桌面，双栏（导航栏 + 列表 + 聊天）。
  expanded,

  /// ≥ 1240：桌面宽屏，双栏 + 更宽侧栏 + 聊天内容居中收窄。
  large;

  static WindowSizeClass of(double width) {
    if (width < AppLayout.mediumMin) return WindowSizeClass.compact;
    if (width < AppLayout.expandedMin) return WindowSizeClass.medium;
    if (width < AppLayout.largeMin) return WindowSizeClass.expanded;
    return WindowSizeClass.large;
  }

  bool get isCompact => this == WindowSizeClass.compact;

  /// 是否显示一等公民式导航栏（medium 起）。
  bool get hasRail => this != WindowSizeClass.compact;

  /// 是否列表与聊天并排双栏（expanded 起）。
  bool get isTwoPane =>
      this == WindowSizeClass.expanded || this == WindowSizeClass.large;
}

/// 布局断点与关键尺寸。
abstract final class AppLayout {
  // --- Material 3 窗口尺寸类断点 ---
  static const double mediumMin = 600;
  static const double expandedMin = 840;
  static const double largeMin = 1240;

  /// 旧的宽屏（双栏）断点，逐步被 [WindowSizeClass] 取代，暂留以兼容未迁移代码。
  static const double wideBreakpoint = 860;

  /// 聊天内容（消息列表 / 输入框）最大宽度，超宽屏时居中收窄。
  static const double chatContentMaxWidth = 760;

  /// 底部弹窗统一最大宽度（内容密集型弹窗可单独覆盖）。
  static const double sheetMaxWidth = 680;

  // --- 头像尺寸 ---
  static const double avatarXs = 24;
  static const double avatarSm = 30;
  static const double avatarMd = 40;
  static const double avatarLg = 44;
  static const double avatarXl = 52;

  /// 双栏布局下侧栏宽度——随总宽平滑缩放，避免跳变。
  static double sidePanelWidth(double totalWidth) {
    return (totalWidth * 0.32).clamp(320.0, 420.0).toDouble();
  }
}
