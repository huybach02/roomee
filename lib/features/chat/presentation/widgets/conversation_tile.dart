import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/core/widgets/app_popup_menu.dart';

/// Một dòng trong danh sách cuộc trò chuyện.
class ConversationTile extends StatefulWidget {
  final Widget avatar;
  final String title;
  final String preview;
  final String? time;
  final bool isUnread;
  final bool isAwaitingReply;
  final bool isMentioned;
  final bool isPinned;

  /// Nhãn đứng sau tên.
  final Widget? label;

  /// Làm mờ khi không còn nhắn được.
  final bool isDimmed;
  final VoidCallback onTap;

  /// Ghim hoặc bỏ ghim, chọn từ menu khi nhấn giữ; null là không ghim được.
  final Future<void> Function(bool isPinned)? onPinChanged;

  const ConversationTile({
    super.key,
    required this.avatar,
    required this.title,
    required this.preview,
    this.time,
    this.isUnread = false,
    this.isAwaitingReply = false,
    this.isMentioned = false,
    this.isPinned = false,
    this.label,
    this.isDimmed = false,
    required this.onTap,
    this.onPinChanged,
  });

  @override
  State<ConversationTile> createState() => _ConversationTileState();
}

class _ConversationTileState extends State<ConversationTile> {
  Offset _tapPosition = Offset.zero;
  bool _isMenuOpen = false;

  Future<void> _openMenu(
    Future<void> Function(bool isPinned) onPinChanged,
  ) async {
    HapticFeedback.mediumImpact();
    // Danh sách có thể đổi trong lúc menu mở, nên giữ lại lựa chọn đã hiện.
    final isPinned = widget.isPinned;
    setState(() => _isMenuOpen = true);
    final next = await AppPopupMenu.showAt<bool>(
      context,
      position: _tapPosition,
      items: [
        AppMenuItem(
          value: !isPinned,
          title: t(isPinned ? 'chatUnpinConversation' : 'chatPinConversation'),
          icon: isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
        ),
      ],
    );
    if (mounted) setState(() => _isMenuOpen = false);
    if (next == null) return;
    try {
      await onPinChanged(next);
    } catch (e) {
      if (!mounted) return;
      AppNotification.showError(
        context,
        e is ApiException ? e.message : t('errors.unexpected'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Danh sách có thể đổi trong lúc menu mở, nên giữ lại hàm của lúc nhấn.
    final onPinChanged = widget.onPinChanged;
    return InkWell(
      onTap: widget.onTap,
      onTapDown: (details) => _tapPosition = details.globalPosition,
      onLongPress: onPinChanged != null
          ? () => _openMenu(onPinChanged)
          : null,
      child: Ink(
        color: _isMenuOpen ? DefaultColors.background : null,
        child: Opacity(
          opacity: widget.isDimmed ? 0.5 : 1,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                widget.avatar,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    widget.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: FontSizes.standardUp,
                                      fontWeight: widget.isUnread
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                      color: DefaultColors.textPrimary,
                                    ),
                                  ),
                                ),
                                if (widget.label != null) ...[
                                  const SizedBox(width: 6),
                                  widget.label!,
                                ],
                              ],
                            ),
                          ),
                          if (widget.isPinned)
                            const Padding(
                              padding: EdgeInsets.only(left: 8),
                              child: Icon(
                                Icons.push_pin_rounded,
                                size: 14,
                                color: DefaultColors.textHint,
                              ),
                            ),
                          if (widget.time != null) ...[
                            const SizedBox(width: 8),
                            Text(
                              widget.time!,
                              style: const TextStyle(
                                fontSize: FontSizes.small,
                                color: DefaultColors.textHint,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              widget.preview,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: FontSizes.standard,
                                fontWeight: widget.isUnread
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                                color: widget.isUnread
                                    ? DefaultColors.textPrimary
                                    : DefaultColors.textSecondary,
                              ),
                            ),
                          ),
                          if (widget.isMentioned)
                            const Padding(
                              padding: EdgeInsets.only(left: 8),
                              child: Icon(
                                Icons.alternate_email_rounded,
                                size: 16,
                                color: DefaultColors.secondary,
                              ),
                            ),
                          if (widget.isAwaitingReply)
                            Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: AppBadge(
                                text: t('chatAwaitingLabel'),
                                color: DefaultColors.warning,
                              ),
                            ),
                          if (widget.isUnread)
                            Container(
                              width: 8,
                              height: 8,
                              margin: const EdgeInsets.only(left: 8),
                              decoration: const BoxDecoration(
                                color: DefaultColors.secondary,
                                shape: BoxShape.circle,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
