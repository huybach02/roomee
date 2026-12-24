import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/chat_message_model.dart';
import 'package:roomee/core/widgets/app_bottom_sheet.dart';
import 'package:roomee/features/chat/chat_formatter.dart';

String _preview(ChatMessageModel message) {
  final content = ChatFormatter.contentPreview(message);
  return message.isInternal ? '${ChatFormatter.noteMark} $content' : content;
}

/// Thanh ghim trên đầu màn chat: hiện tin ghim gần nhất.
class PinnedBar extends StatelessWidget {
  /// Tin ghim sau đứng trước, không rỗng.
  final List<ChatMessageModel> pins;
  final ValueChanged<ChatMessageModel> onOpen;
  final VoidCallback onShowAll;

  const PinnedBar({
    super.key,
    required this.pins,
    required this.onOpen,
    required this.onShowAll,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: DefaultColors.background,
      child: InkWell(
        onTap: () => onOpen(pins.first),
        child: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Row(
            children: [
              const Icon(
                Icons.push_pin_outlined,
                size: 18,
                color: DefaultColors.secondary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _preview(pins.first),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: FontSizes.standard,
                    color: DefaultColors.textPrimary,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onShowAll,
                iconAlignment: IconAlignment.end,
                icon: const Icon(Icons.expand_more_rounded),
                label: Text('${pins.length}'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Người dùng chọn mở một tin ghim, hoặc bỏ ghim.
typedef PinnedMessagesResult = ({ChatMessageModel message, bool isUnpin});

class PinnedMessagesSheet extends StatelessWidget {
  final List<ChatMessageModel> pins;
  final String Function(ChatMessageModel message) nameOf;
  final bool canUnpin;

  const PinnedMessagesSheet({
    super.key,
    required this.pins,
    required this.nameOf,
    required this.canUnpin,
  });

  static Future<PinnedMessagesResult?> show(
    BuildContext context, {
    required List<ChatMessageModel> pins,
    required String Function(ChatMessageModel message) nameOf,
    required bool canUnpin,
  }) {
    return AppBottomSheet.show<PinnedMessagesResult>(
      context,
      title: t('chatPinnedMessages'),
      builder: (_) =>
          PinnedMessagesSheet(pins: pins, nameOf: nameOf, canUnpin: canUnpin),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        for (final message in pins)
          ListTile(
            title: Text(
              nameOf(message),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: FontSizes.small,
                fontWeight: FontWeight.w600,
                color: DefaultColors.textSecondary,
              ),
            ),
            subtitle: Text(
              _preview(message),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: FontSizes.standard,
                color: DefaultColors.textPrimary,
              ),
            ),
            onTap: () =>
                Navigator.of(context).pop((message: message, isUnpin: false)),
            trailing: canUnpin
                ? IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: DefaultColors.textSecondary,
                    ),
                    tooltip: t('chatActionUnpin'),
                    onPressed: () => Navigator.of(
                      context,
                    ).pop((message: message, isUnpin: true)),
                  )
                : null,
          ),
      ],
    );
  }
}
