import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

import '../util/app_feedback.dart';
import 'image_preview_item.dart';
import 'resp_image_cache_manager.dart';
import 'image_save_service.dart';

Future<void> showImageGalleryPreview(
  BuildContext context, {
  required List<ImagePreviewItem> items,
  required String initialId,
}) {
  final liveItems = items
      .where((item) => item.url.trim().isNotEmpty)
      .toList(growable: false);
  if (liveItems.isEmpty) return Future.value();
  final initialIndex = liveItems.indexWhere((item) => item.id == initialId);
  return showDialog<void>(
    context: context,
    builder: (context) => ImageGalleryPreviewDialog(
      items: liveItems,
      initialIndex: initialIndex < 0 ? 0 : initialIndex,
    ),
  );
}

class ImageGalleryPreviewDialog extends StatefulWidget {
  const ImageGalleryPreviewDialog({
    super.key,
    required this.items,
    this.initialIndex = 0,
    this.saveService,
  }) : assert(items.length > 0, 'Image preview requires at least one image.');

  final List<ImagePreviewItem> items;
  final int initialIndex;
  final ImageSaveService? saveService;

  @override
  State<ImageGalleryPreviewDialog> createState() =>
      _ImageGalleryPreviewDialogState();
}

class _ImageGalleryPreviewDialogState extends State<ImageGalleryPreviewDialog> {
  static const _chromeAutoHideDelay = Duration(seconds: 3);

  late final PageController _pageController;
  late final ImageSaveService _saveService;
  PlatformImageSaveService? _ownedSaveService;
  Timer? _chromeTimer;
  var _currentIndex = 0;
  var _chromeVisible = true;
  var _actionMenuVisible = false;
  var _saving = false;

  ImagePreviewItem get _currentItem => widget.items[_currentIndex];

  bool get _hasMultipleImages => widget.items.length > 1;

  bool get _canGoPrevious => _currentIndex > 0;

  bool get _canGoNext => _currentIndex + 1 < widget.items.length;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.items.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
    _ownedSaveService = widget.saveService == null
        ? PlatformImageSaveService()
        : null;
    _saveService = widget.saveService ?? _ownedSaveService!;
    _scheduleChromeAutoHide();
  }

  @override
  void dispose() {
    _chromeTimer?.cancel();
    _pageController.dispose();
    _ownedSaveService?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.arrowLeft): _PreviousImageIntent(),
        SingleActivator(LogicalKeyboardKey.arrowRight): _NextImageIntent(),
        SingleActivator(LogicalKeyboardKey.escape): _ClosePreviewIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _PreviousImageIntent: CallbackAction<_PreviousImageIntent>(
            onInvoke: (_) {
              _goPrevious();
              return null;
            },
          ),
          _NextImageIntent: CallbackAction<_NextImageIntent>(
            onInvoke: (_) {
              _goNext();
              return null;
            },
          ),
          _ClosePreviewIntent: CallbackAction<_ClosePreviewIntent>(
            onInvoke: (_) {
              Navigator.of(context).maybePop();
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: Dialog.fullscreen(
            backgroundColor: Colors.black,
            child: Stack(
              children: [
                Positioned.fill(child: _buildGallery()),
                Positioned.fill(
                  child: _PreviewChrome(
                    visible: _chromeVisible,
                    label: '${_currentIndex + 1}/${widget.items.length}',
                    saving: _saving,
                    showSideNavigation:
                        _hasMultipleImages &&
                        MediaQuery.sizeOf(context).width >= 720,
                    canGoPrevious: _canGoPrevious,
                    canGoNext: _canGoNext,
                    onPrevious: _goPrevious,
                    onNext: _goNext,
                    onClose: () => Navigator.of(context).maybePop(),
                    onActionMenuOpened: _handleActionMenuOpened,
                    onActionMenuCanceled: _handleActionMenuCanceled,
                    onActionMenuSelected: _handleToolbarAction,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGallery() {
    return PhotoViewGallery.builder(
      itemCount: widget.items.length,
      pageController: _pageController,
      scrollPhysics: const BouncingScrollPhysics(),
      backgroundDecoration: const BoxDecoration(color: Colors.black),
      loadingBuilder: (context, _) =>
          const Center(child: CircularProgressIndicator(color: Colors.white)),
      onPageChanged: _handlePageChanged,
      builder: (context, index) {
        return PhotoViewGalleryPageOptions(
          imageProvider: CachedNetworkImageProvider(
            widget.items[index].url,
            cacheManager: RespImageCacheManager.instance,
          ),
          minScale: PhotoViewComputedScale.contained,
          maxScale: PhotoViewComputedScale.covered * 4,
          onTapUp: (_, _, _) => _toggleChrome(),
        );
      },
    );
  }

  void _handlePageChanged(int index) {
    setState(() {
      _currentIndex = index;
      _chromeVisible = true;
      _actionMenuVisible = false;
    });
    _scheduleChromeAutoHide();
  }

  void _goPrevious() {
    _goToIndex(_currentIndex - 1);
  }

  void _goNext() {
    _goToIndex(_currentIndex + 1);
  }

  void _goToIndex(int index) {
    if (index < 0 || index >= widget.items.length || index == _currentIndex) {
      return;
    }
    setState(() {
      _currentIndex = index;
      _chromeVisible = true;
      _actionMenuVisible = false;
    });
    _scheduleChromeAutoHide();
    unawaited(
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _handleToolbarAction(_PreviewAction action) {
    _chromeTimer?.cancel();
    setState(() {
      _chromeVisible = true;
      _actionMenuVisible = false;
    });
    if (action == _PreviewAction.save) {
      unawaited(_saveCurrent());
      return;
    }
    unawaited(_copyCurrentUrl());
  }

  void _handleActionMenuOpened() {
    _chromeTimer?.cancel();
    setState(() {
      _chromeVisible = true;
      _actionMenuVisible = true;
    });
  }

  void _handleActionMenuCanceled() {
    if (!_actionMenuVisible) return;
    setState(() {
      _actionMenuVisible = false;
    });
    _scheduleChromeAutoHide();
  }

  void _scheduleChromeAutoHide() {
    _chromeTimer?.cancel();
    if (!_chromeVisible || _saving || _actionMenuVisible) return;
    _chromeTimer = Timer(_chromeAutoHideDelay, () {
      if (!mounted || _saving) return;
      setState(() {
        _chromeVisible = false;
        _actionMenuVisible = false;
      });
    });
  }

  void _toggleChrome() {
    if (_chromeVisible && !_saving) {
      _chromeTimer?.cancel();
      setState(() {
        _chromeVisible = false;
        _actionMenuVisible = false;
      });
      return;
    }
    setState(() {
      _chromeVisible = true;
      _actionMenuVisible = false;
    });
    _scheduleChromeAutoHide();
  }

  Future<void> _saveCurrent() async {
    _chromeTimer?.cancel();
    setState(() {
      _saving = true;
      _chromeVisible = true;
      _actionMenuVisible = false;
    });
    try {
      final result = await _saveService.saveNetworkImage(_currentItem.url);
      if (!mounted) return;
      if (result.cancelled) {
        _showFeedback('已取消保存', tone: AppFeedbackTone.info);
      } else if (result.target == ImageSaveTarget.gallery) {
        _showFeedback('已保存到相册', tone: AppFeedbackTone.success);
      } else {
        _showFeedback('图片已保存', tone: AppFeedbackTone.success);
      }
    } on ImageSaveException catch (error) {
      if (mounted) _showFeedback(error.message, tone: AppFeedbackTone.error);
    } catch (_) {
      if (mounted) _showFeedback('保存图片失败', tone: AppFeedbackTone.error);
    } finally {
      if (mounted) {
        setState(() => _saving = false);
        _scheduleChromeAutoHide();
      }
    }
  }

  Future<void> _copyCurrentUrl() async {
    await Clipboard.setData(ClipboardData(text: _currentItem.url));
    if (!mounted) return;
    _showFeedback('已复制图片链接', tone: AppFeedbackTone.success);
    _scheduleChromeAutoHide();
  }

  void _showFeedback(
    String message, {
    AppFeedbackTone tone = AppFeedbackTone.info,
  }) {
    AppFeedback.show(
      context,
      message: message,
      tone: tone,
      duration: const Duration(milliseconds: 1400),
    );
  }
}

enum _PreviewAction { save, copy }

class _PreviewChrome extends StatelessWidget {
  const _PreviewChrome({
    required this.visible,
    required this.label,
    required this.saving,
    required this.showSideNavigation,
    required this.canGoPrevious,
    required this.canGoNext,
    required this.onPrevious,
    required this.onNext,
    required this.onClose,
    required this.onActionMenuOpened,
    required this.onActionMenuCanceled,
    required this.onActionMenuSelected,
  });

  final bool visible;
  final String label;
  final bool saving;
  final bool showSideNavigation;
  final bool canGoPrevious;
  final bool canGoNext;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onClose;
  final VoidCallback onActionMenuOpened;
  final VoidCallback onActionMenuCanceled;
  final ValueChanged<_PreviewAction> onActionMenuSelected;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        key: const ValueKey('image-preview-chrome-opacity'),
        opacity: visible ? 1 : 0,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        child: Stack(
          fit: StackFit.expand,
          children: [
            _PreviewTopBar(
              label: label,
              saving: saving,
              onClose: onClose,
              onActionMenuOpened: onActionMenuOpened,
              onActionMenuCanceled: onActionMenuCanceled,
              onActionMenuSelected: onActionMenuSelected,
            ),
            if (showSideNavigation) ...[
              _NavigationButton(
                alignment: Alignment.centerLeft,
                tooltip: '上一张图片',
                icon: Icons.chevron_left,
                onPressed: canGoPrevious ? onPrevious : null,
              ),
              _NavigationButton(
                alignment: Alignment.centerRight,
                tooltip: '下一张图片',
                icon: Icons.chevron_right,
                onPressed: canGoNext ? onNext : null,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PreviewTopBar extends StatelessWidget {
  const _PreviewTopBar({
    required this.label,
    required this.saving,
    required this.onClose,
    required this.onActionMenuOpened,
    required this.onActionMenuCanceled,
    required this.onActionMenuSelected,
  });

  final String label;
  final bool saving;
  final VoidCallback onClose;
  final VoidCallback onActionMenuOpened;
  final VoidCallback onActionMenuCanceled;
  final ValueChanged<_PreviewAction> onActionMenuSelected;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xB0000000), Color(0x00000000)],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
            child: SizedBox(
              height: 48,
              child: Row(
                children: [
                  _ChromeIconButton(
                    tooltip: '关闭',
                    onPressed: onClose,
                    icon: const Icon(Icons.close),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        label,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                  ),
                  saving
                      ? const _SavingIndicatorButton()
                      : _PreviewActionMenu(
                          onOpened: onActionMenuOpened,
                          onCanceled: onActionMenuCanceled,
                          onSelected: onActionMenuSelected,
                        ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PreviewActionMenu extends StatelessWidget {
  const _PreviewActionMenu({
    required this.onOpened,
    required this.onCanceled,
    required this.onSelected,
  });

  final VoidCallback onOpened;
  final VoidCallback onCanceled;
  final ValueChanged<_PreviewAction> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_PreviewAction>(
      tooltip: '更多操作',
      iconColor: Colors.white,
      onOpened: onOpened,
      onCanceled: onCanceled,
      onSelected: onSelected,
      itemBuilder: (context) => const [
        PopupMenuItem(
          key: ValueKey('image-preview-save-action'),
          value: _PreviewAction.save,
          child: _PreviewMenuRow(icon: Icons.download_rounded, label: '保存图片'),
        ),
        PopupMenuItem(
          key: ValueKey('image-preview-copy-action'),
          value: _PreviewAction.copy,
          child: _PreviewMenuRow(icon: Icons.link, label: '复制图片链接'),
        ),
      ],
      icon: const Icon(Icons.more_vert),
      style: IconButton.styleFrom(
        backgroundColor: Colors.black.withValues(alpha: 0.24),
      ),
    );
  }
}

class _PreviewMenuRow extends StatelessWidget {
  const _PreviewMenuRow({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 20, color: scheme.onSurfaceVariant),
        const SizedBox(width: 12),
        Text(label),
      ],
    );
  }
}

class _SavingIndicatorButton extends StatelessWidget {
  const _SavingIndicatorButton();

  @override
  Widget build(BuildContext context) {
    return const _ChromeIconButton(
      tooltip: '保存中',
      onPressed: null,
      icon: SizedBox.square(
        dimension: 18,
        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
      ),
    );
  }
}

class _ChromeIconButton extends StatelessWidget {
  const _ChromeIconButton({
    required this.tooltip,
    required this.onPressed,
    required this.icon,
  });

  final String tooltip;
  final VoidCallback? onPressed;
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      color: Colors.white,
      style: IconButton.styleFrom(
        backgroundColor: Colors.black.withValues(alpha: 0.24),
        disabledBackgroundColor: Colors.black.withValues(alpha: 0.14),
        disabledForegroundColor: Colors.white.withValues(alpha: 0.42),
      ),
      onPressed: onPressed,
      icon: icon,
    );
  }
}

class _NavigationButton extends StatelessWidget {
  const _NavigationButton({
    required this.alignment,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final Alignment alignment;
  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Align(
        alignment: alignment,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: IconButton(
            tooltip: tooltip,
            onPressed: onPressed,
            color: Colors.white,
            style: IconButton.styleFrom(
              backgroundColor: Colors.black.withValues(alpha: 0.28),
              disabledBackgroundColor: Colors.black.withValues(alpha: 0.10),
              disabledForegroundColor: Colors.white.withValues(alpha: 0.36),
            ),
            iconSize: 30,
            icon: Icon(icon),
          ),
        ),
      ),
    );
  }
}

class _PreviousImageIntent extends Intent {
  const _PreviousImageIntent();
}

class _NextImageIntent extends Intent {
  const _NextImageIntent();
}

class _ClosePreviewIntent extends Intent {
  const _ClosePreviewIntent();
}
