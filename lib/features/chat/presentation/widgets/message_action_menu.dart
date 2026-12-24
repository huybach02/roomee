import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';

enum MessageAction {
  reply('chatActionReply', Icons.reply_rounded),
  copy('chatActionCopy', Icons.copy_rounded),
  download('chatActionDownload', Icons.download_rounded),
  recall('chatActionRecall', Icons.undo_rounded, isDanger: true),
  hide('chatActionDelete', Icons.delete_outline_rounded, isDanger: true);

  final String labelKey;
  final IconData icon;
  final bool isDanger;

  const MessageAction(this.labelKey, this.icon, {this.isDanger = false});
}

/// Menu mở khi nhấn giữ một tin: tin được giữ nguyên chỗ, xung quanh tối đi,
/// các lựa chọn xếp thành lưới ngay bên dưới.
class MessageActionMenu extends StatelessWidget {
  static const int _columns = 4;
  static const double _cellWidth = 72;

  /// Vẽ lại tin thay vì khoét nền, vì bàn phím đóng lại sẽ làm tin gốc xê dịch.
  final Widget bubble;

  /// Vị trí của tin trên màn hình.
  final Rect rect;
  final bool isMine;
  final List<MessageAction> actions;

  const MessageActionMenu({
    super.key,
    required this.bubble,
    required this.rect,
    required this.isMine,
    required this.actions,
  });

  /// null nếu người dùng đóng menu mà không chọn gì.
  static Future<MessageAction?> show(
    BuildContext context, {
    required Widget bubble,
    required Rect rect,
    required bool isMine,
    required List<MessageAction> actions,
  }) {
    HapticFeedback.mediumImpact();
    return showGeneralDialog<MessageAction>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 150),
      transitionBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
      pageBuilder: (_, _, _) => MessageActionMenu(
        bubble: bubble,
        rect: rect,
        isMine: isMine,
        actions: actions,
      ),
    );
  }

  Widget _buildCell(BuildContext context, MessageAction action) {
    final color = action.isDanger ? DefaultColors.danger : null;
    return InkWell(
      onTap: () => Navigator.of(context).pop(action),
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: _cellWidth,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(action.icon, color: color ?? DefaultColors.primary),
              const SizedBox(height: 6),
              Text(
                t(action.labelKey),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: FontSizes.small,
                  color: color ?? DefaultColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return CustomSingleChildLayout(
      delegate: _MenuLayout(
        rect: rect,
        isMine: isMine,
        safeArea: EdgeInsets.only(
          left: 12,
          right: 12,
          top: media.padding.top + 12,
          bottom: max(media.padding.bottom, media.viewInsets.bottom) + 12,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: isMine
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          // Tin quá dài thì co lại để luôn đủ chỗ cho các lựa chọn.
          Flexible(
            child: IgnorePointer(
              child: SingleChildScrollView(
                child: SizedBox(
                  width: rect.width,
                  child: Material(
                    type: MaterialType.transparency,
                    child: bubble,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Material(
            color: DefaultColors.white,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: SizedBox(
                width: _cellWidth * min(actions.length, _columns),
                child: Wrap(
                  children: [
                    for (final action in actions) _buildCell(context, action),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Đặt tin đúng chỗ cũ, chỉ dời khi menu tràn ra ngoài màn hình.
class _MenuLayout extends SingleChildLayoutDelegate {
  final Rect rect;
  final bool isMine;
  final EdgeInsets safeArea;

  const _MenuLayout({
    required this.rect,
    required this.isMine,
    required this.safeArea,
  });

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen().deflate(safeArea);

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final left = isMine ? rect.right - childSize.width : rect.left;
    return Offset(
      left.clamp(safeArea.left, size.width - safeArea.right - childSize.width),
      rect.top.clamp(
        safeArea.top,
        size.height - safeArea.bottom - childSize.height,
      ),
    );
  }

  @override
  bool shouldRelayout(_MenuLayout oldDelegate) =>
      rect != oldDelegate.rect ||
      isMine != oldDelegate.isMine ||
      safeArea != oldDelegate.safeArea;
}
