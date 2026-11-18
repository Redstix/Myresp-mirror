import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../data/note_message.dart';
import '../../data/note_strokes.dart';
import '../theme/app_dimens.dart';
import '../util/app_feedback.dart';
import 'note_canvas.dart';
import 'note_canvas_controller.dart';
import 'note_thumbnail_renderer.dart';

Future<NoteMessageDraft?> showNoteEditorRoute(
  BuildContext context, {
  NoteStrokeDocument? initialDocument,
}) {
  return Navigator.of(context).push<NoteMessageDraft>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (context) => NoteEditorRoute(initialDocument: initialDocument),
    ),
  );
}

class NoteEditorRoute extends StatefulWidget {
  const NoteEditorRoute({super.key, this.initialDocument});

  final NoteStrokeDocument? initialDocument;

  @override
  State<NoteEditorRoute> createState() => _NoteEditorRouteState();
}

class _NoteEditorRouteState extends State<NoteEditorRoute> {
  static const _swatches = <Color>[
    Color(0xFF111827),
    Color(0xFFDC2626),
    Color(0xFF2563EB),
    Color(0xFF059669),
    Color(0xFFF59E0B),
  ];

  static const _thumbnailRenderer = NoteThumbnailRenderer();

  late final NoteDrawingController _drawingController;
  Uint8List? _backgroundBytes;
  String _backgroundFileName = '';
  Size _lastCanvasSize = Size.zero;
  var _exporting = false;

  @override
  void initState() {
    super.initState();
    _drawingController = NoteDrawingController(
      initialDocument: widget.initialDocument,
    );
  }

  @override
  void dispose() {
    _drawingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('笔记'),
        actions: [
          IconButton(
            tooltip: '发送',
            onPressed: _exporting ? null : _send,
            icon: _exporting
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final canvasSize = _editingCanvasSize();
                _lastCanvasSize = canvasSize;
                return ColoredBox(
                  color: scheme.surfaceContainerLowest,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: NoteCanvas(
                      controller: _drawingController,
                      size: canvasSize,
                      backgroundBytes: _backgroundBytes,
                    ),
                  ),
                );
              },
            ),
          ),
          _NoteEditorToolbar(
            controller: _drawingController,
            swatches: _swatches,
            onPickBackground: _pickBackground,
          ),
        ],
      ),
    );
  }

  Size _editingCanvasSize() {
    final documentSize = widget.initialDocument?.canvasSize ?? Size.zero;
    if (documentSize.width > 0 && documentSize.height > 0) {
      return documentSize;
    }
    return NoteCanvasProfile.canvasSize;
  }

  Future<void> _pickBackground() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.single;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      if (!mounted) return;
      AppFeedback.info(context, '当前平台未返回文件内容');
      return;
    }
    setState(() {
      _backgroundBytes = Uint8List.fromList(bytes);
      _backgroundFileName = file.name;
    });
  }

  Future<void> _send() async {
    if (!_drawingController.hasContent && _backgroundBytes == null) {
      AppFeedback.info(context, '笔记为空');
      return;
    }
    setState(() => _exporting = true);
    try {
      final canvasSize = _lastCanvasSize.width > 0 && _lastCanvasSize.height > 0
          ? _lastCanvasSize
          : _editingCanvasSize();
      final editingDocument = _drawingController.toDocument(
        canvasSize: canvasSize,
        backgroundFileName: _backgroundFileName,
      );
      final document = editingDocument.scaledTo(NoteCanvasProfile.canvasSize);
      final thumbnail = await _thumbnailRenderer.render(
        document: document,
        canvasSize: NoteCanvasProfile.canvasSize,
        pixelRatio: 1,
        backgroundBytes: _backgroundBytes,
      );
      final now = DateTime.now().millisecondsSinceEpoch;
      if (!mounted) return;
      Navigator.of(context).pop(
        NoteMessageDraft(
          previewFileName: 'note_$now.png',
          previewBytes: thumbnail.bytes,
          width: thumbnail.width,
          height: thumbnail.height,
          strokesJson: document.encodeXy(
            strokeDensity: NoteCanvasProfile.adaptationDensity,
          ),
          backgroundFileName: _backgroundFileName,
          backgroundBytes: _backgroundBytes ?? const <int>[],
          extendJson: NoteCanvasExtend(
            density: NoteCanvasProfile.adaptationDensity,
            screenWidth: NoteCanvasProfile.screenWidth,
            screenHeight: NoteCanvasProfile.screenHeight,
            leftMargin: 0,
            topMargin: 0,
            width: NoteCanvasProfile.canvasWidth.round(),
            height: NoteCanvasProfile.canvasHeight.round(),
          ).encode(),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _exporting = false);
      AppFeedback.error(context, '笔记导出失败');
    }
  }
}

class _NoteEditorToolbar extends StatelessWidget {
  const _NoteEditorToolbar({
    required this.controller,
    required this.swatches,
    required this.onPickBackground,
  });

  final NoteDrawingController controller;
  final List<Color> swatches;
  final VoidCallback onPickBackground;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainer,
      elevation: 2,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) {
              return LayoutBuilder(
                builder: (context, constraints) {
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          _ToolbarIconButton(
                            tooltip: '背景',
                            onPressed: onPickBackground,
                            icon: Icons.image_outlined,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          _ToolbarIconButton(
                            tooltip: '撤销',
                            onPressed: controller.canUndo
                                ? controller.undo
                                : null,
                            icon: Icons.undo,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          _ToolbarIconButton(
                            tooltip: '清空',
                            onPressed: controller.hasContent
                                ? controller.clear
                                : null,
                            icon: Icons.delete_outline,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: _BrushTypeSelector(controller: controller),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Row(
                        children: [
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: constraints.maxWidth * 0.52,
                            ),
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final color in swatches) ...[
                                    _ColorSwatchButton(
                                      color: color,
                                      selected: controller.penColor == color,
                                      onTap: () =>
                                          controller.setPenColor(color),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          Icon(
                            Icons.line_weight,
                            size: 20,
                            color: scheme.onSurfaceVariant,
                          ),
                          Expanded(
                            child: Slider(
                              value: controller.strokeWidth,
                              min: 1.5,
                              max: 18,
                              divisions: 11,
                              onChanged: controller.setStrokeWidth,
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ToolbarIconButton extends StatelessWidget {
  const _ToolbarIconButton({
    required this.tooltip,
    required this.onPressed,
    required this.icon,
  });

  final String tooltip;
  final VoidCallback? onPressed;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return IconButton.filledTonal(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(40),
        minimumSize: const Size.square(40),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

class _BrushTypeSelector extends StatelessWidget {
  const _BrushTypeSelector({required this.controller});

  final NoteDrawingController controller;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<NoteDrawType>(
      showSelectedIcon: false,
      selected: {controller.drawType},
      onSelectionChanged: (selection) {
        if (selection.isEmpty) return;
        controller.setDrawType(selection.single);
      },
      segments: const [
        ButtonSegment(
          value: NoteDrawType.curve,
          icon: Icon(Icons.gesture),
          tooltip: '画笔',
        ),
        ButtonSegment(
          value: NoteDrawType.line,
          icon: Icon(Icons.horizontal_rule),
          tooltip: '直线',
        ),
        ButtonSegment(
          value: NoteDrawType.dash,
          icon: Icon(Icons.more_horiz),
          tooltip: '虚线',
        ),
        ButtonSegment(
          value: NoteDrawType.dashLine,
          icon: Icon(Icons.linear_scale),
          tooltip: '虚线直线',
        ),
        ButtonSegment(
          value: NoteDrawType.markerCurve,
          icon: Icon(Icons.border_color_outlined),
          tooltip: '荧光笔',
        ),
      ],
    );
  }
}

class _ColorSwatchButton extends StatelessWidget {
  const _ColorSwatchButton({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: '颜色',
      child: InkResponse(
        onTap: onTap,
        radius: 18,
        child: Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
              width: selected ? 3 : 1,
            ),
          ),
        ),
      ),
    );
  }
}
