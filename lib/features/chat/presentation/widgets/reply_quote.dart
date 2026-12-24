import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/models/chat_message_model.dart';
import 'package:roomee/features/chat/chat_formatter.dart';

/// Khung trích tin được trả lời.
class ReplyQuote extends StatelessWidget {
  final ChatMessageModel message;
  final String senderName;
  final VoidCallback? onTap;

  /// Khác null thì có nút bỏ trích dẫn.
  final VoidCallback? onRemove;

  const ReplyQuote({
    super.key,
    required this.message,
    required this.senderName,
    this.onTap,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final image =
        message.images.firstOrNull?.thumbnailUrl ??
        message.listing?.coverImageUrl;

    return Material(
      color: DefaultColors.background,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: const BoxDecoration(
            border: Border(
              left: BorderSide(color: DefaultColors.secondary, width: 3),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: onRemove != null
                ? MainAxisSize.max
                : MainAxisSize.min,
            children: [
              if (image != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.network(
                    image,
                    width: 36,
                    height: 36,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => const SizedBox.square(
                      dimension: 36,
                      child: Icon(
                        Icons.image_outlined,
                        color: DefaultColors.textHint,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                fit: onRemove != null ? FlexFit.tight : FlexFit.loose,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      senderName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: FontSizes.small,
                        fontWeight: FontWeight.w600,
                        color: DefaultColors.secondary,
                      ),
                    ),
                    Text(
                      ChatFormatter.contentPreview(message),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: FontSizes.small,
                        color: DefaultColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (onRemove != null)
                IconButton(
                  icon: const Icon(
                    Icons.close_rounded,
                    size: 20,
                    color: DefaultColors.textSecondary,
                  ),
                  onPressed: onRemove,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
