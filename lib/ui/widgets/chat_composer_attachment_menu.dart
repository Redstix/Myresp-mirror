import 'package:flutter/material.dart';

import '../theme/app_dimens.dart';

enum ChatComposerAttachmentAction {
  image(Icons.image_outlined, '图片'),
  video(Icons.movie_outlined, '视频'),
  note(Icons.edit_note_outlined, '笔记');

  const ChatComposerAttachmentAction(this.icon, this.label);

  final IconData icon;
  final String label;
}

class ChatComposerAttachmentMenu extends StatefulWidget {
  const ChatComposerAttachmentMenu({
    super.key,
    required this.enabled,
    required this.busy,
    required this.onSelected,
  });

  final bool enabled;
  final bool busy;
  final ValueChanged<ChatComposerAttachmentAction> onSelected;

  @override
  State<ChatComposerAttachmentMenu> createState() =>
      _ChatComposerAttachmentMenuState();
}

class _ChatComposerAttachmentMenuState
    extends State<ChatComposerAttachmentMenu> {
  final _menuController = MenuController();

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      controller: _menuController,
      alignmentOffset: const Offset(0, -AppSpacing.sm),
      style: MenuStyle(
        elevation: const WidgetStatePropertyAll(6),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(vertical: AppSpacing.xs),
        ),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.lg),
          ),
        ),
      ),
      menuChildren: [
        for (final action in ChatComposerAttachmentAction.values)
          _AttachmentMenuButton(
            action: action,
            onPressed: () {
              _menuController.close();
              widget.onSelected(action);
            },
          ),
      ],
      builder: (context, controller, child) {
        return IconButton(
          tooltip: widget.busy ? '正在上传文件' : '添加附件',
          onPressed: widget.enabled ? _toggleMenu : null,
          icon: widget.busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : AnimatedRotation(
                  turns: controller.isOpen ? 0.125 : 0,
                  duration: AppDurations.fast,
                  curve: Curves.easeOutCubic,
                  child: const Icon(Icons.attach_file_rounded),
                ),
        );
      },
    );
  }

  void _toggleMenu() {
    if (_menuController.isOpen) {
      _menuController.close();
    } else {
      _menuController.open();
    }
  }
}

class _AttachmentMenuButton extends StatelessWidget {
  const _AttachmentMenuButton({required this.action, required this.onPressed});

  final ChatComposerAttachmentAction action;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MenuItemButton(
      onPressed: onPressed,
      leadingIcon: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          shape: BoxShape.circle,
        ),
        child: Icon(action.icon, color: scheme.onPrimaryContainer, size: 20),
      ),
      child: SizedBox(
        width: 148,
        child: Text(
          action.label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      ),
    );
  }
}
