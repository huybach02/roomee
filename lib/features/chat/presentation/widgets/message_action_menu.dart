import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/utils/constanst.dart';

enum MessageAction {
  reply('chatActionReply', Icons.reply_rounded),
  copy('chatActionCopy', Icons.copy_rounded),
  pin('chatActionPin', Icons.push_pin_outlined),
  unpin('chatActionUnpin', Icons.push_pin_rounded),
  download('chatActionDownload', Icons.download_rounded),
  recall('chatActionRecall', Icons.undo_rounded, isDanger: true),
  hide('chatActionDelete', Icons.delete_outline_rounded, isDanger: true);

  final String labelKey;
  final IconData icon;
  final bool isDanger;

  const MessageAction(this.labelKey, this.icon, {this.isDanger = false});
}

/// Người dùng chọn một thao tác, hoặc một reaction.
typedef MessageMenuResult = ({MessageAction? action, String? emoji});

/// Menu mở khi nhấn giữ một tin: tin được giữ nguyên chỗ, xung quanh tối đi,
/// các reaction nằm phía trên, các lựa chọn xếp thành lưới ngay bên dưới.
class MessageActionMenu extends StatelessWidget {
  static const int _columns = 4;
  static const double _cellWidth = 72;
  static const double _reactionSize = 44;
  static const double _gap = 8;

  /// Vẽ lại tin thay vì khoét nền, vì bàn phím đóng lại sẽ làm tin gốc xê dịch.
  final Widget bubble;

  /// Vị trí của tin trên màn hình.
  final Rect rect;
  final bool isMine;
  final List<MessageAction> actions;

  /// Có thả reaction được không.
  final bool canReact;

  /// Reaction đang có của người xem.
  final String? myReaction;

  const MessageActionMenu({
    super.key,
    required this.bubble,
    required this.rect,
    required this.isMine,
    required this.actions,
    this.canReact = false,
    this.myReaction,
  });

  /// null nếu người dùng đóng menu mà không chọn gì.
  static Future<MessageMenuResult?> show(
    BuildContext context, {
    required Widget bubble,
    required Rect rect,
    required bool isMine,
    required List<MessageAction> actions,
    bool canReact = false,
    String? myReaction,
  }) {
    HapticFeedback.mediumImpact();
    return showGeneralDialog<MessageMenuResult>(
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
        canReact: canReact,
        myReaction: myReaction,
      ),
    );
  }

  Widget _buildCell(BuildContext context, MessageAction action) {
    final color = action.isDanger ? DefaultColors.danger : null;
    return InkWell(
      onTap: () => Navigator.of(context).pop((action: action, emoji: null)),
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

  Widget _buildReaction(BuildContext context, String emoji) {
    return InkWell(
      onTap: () => Navigator.of(context).pop((action: null, emoji: emoji)),
      customBorder: const CircleBorder(),
      child: Container(
        width: _reactionSize,
        height: _reactionSize,
        alignment: Alignment.center,
        decoration: emoji == myReaction
            ? const BoxDecoration(
                shape: BoxShape.circle,
                color: DefaultColors.border,
              )
            : null,
        child: Text(emoji, style: const TextStyle(fontSize: 26)),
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
        bubbleOffset: canReact ? _reactionSize + _gap : 0,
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
          if (canReact) ...[
            Material(
              color: DefaultColors.white,
              borderRadius: BorderRadius.circular(_reactionSize / 2),
              clipBehavior: Clip.antiAlias,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final emoji in chatReactions)
                    _buildReaction(context, emoji),
                ],
              ),
            ),
            const SizedBox(height: _gap),
          ],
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
          const SizedBox(height: _gap),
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

  /// Khoảng cách từ mép trên của menu tới tin.
  final double bubbleOffset;
  final EdgeInsets safeArea;

  const _MenuLayout({
    required this.rect,
    required this.isMine,
    required this.bubbleOffset,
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
      (rect.top - bubbleOffset).clamp(
        safeArea.top,
        size.height - safeArea.bottom - childSize.height,
      ),
    );
  }

  @override
  bool shouldRelayout(_MenuLayout oldDelegate) =>
      rect != oldDelegate.rect ||
      isMine != oldDelegate.isMine ||
      bubbleOffset != oldDelegate.bubbleOffset ||
      safeArea != oldDelegate.safeArea;
}
