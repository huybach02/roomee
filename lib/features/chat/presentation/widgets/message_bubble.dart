import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/features/chat/chat_formatter.dart';
import 'package:roomee/features/chat/data/models/chat_message_model.dart';
import 'package:roomee/features/chat/presentation/widgets/listing_card_bubble.dart';

/// Bong bóng tin nhắn: tin của mình nằm bên phải, của phía còn lại nằm bên trái kèm [avatar].
class MessageBubble extends StatelessWidget {
  final bool isMine;
  final String? content;
  final List<ChatMentionModel> mentions;
  final ListingCardModel? listing;
  final String? senderName;
  final bool isOwner;
  final Widget? avatar;

  /// Dòng nhỏ dưới bong bóng: giờ gửi hoặc trạng thái đang gửi.
  final String? caption;

  /// Khác null thì tin gửi lỗi, chạm vào để gửi lại.
  final String? error;
  final VoidCallback? onRetry;
  final VoidCallback? onListingTap;

  const MessageBubble({
    super.key,
    required this.isMine,
    this.content,
    this.mentions = const [],
    this.listing,
    this.senderName,
    this.isOwner = false,
    this.avatar,
    this.caption,
    this.error,
    this.onRetry,
    this.onListingTap,
  });

  Widget _buildSender() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              senderName!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: FontSizes.small,
                fontWeight: FontWeight.w600,
                color: DefaultColors.textSecondary,
              ),
            ),
          ),
          if (isOwner) ...[
            const SizedBox(width: 6),
            AppBadge(text: t('chatOwnerBadge'), color: DefaultColors.secondary),
          ],
        ],
      ),
    );
  }

  Widget _buildText() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isMine ? DefaultColors.primary : DefaultColors.background,
        borderRadius: BorderRadius.circular(16),
        border: isMine ? null : Border.all(color: DefaultColors.border),
      ),
      child: Text.rich(
        TextSpan(
          children: [
            for (final part in ChatFormatter.splitMentions(content!, mentions))
              TextSpan(
                text: part.text,
                style: part.isMention
                    ? const TextStyle(
                        color: DefaultColors.secondary,
                        fontWeight: FontWeight.w600,
                      )
                    : null,
              ),
          ],
        ),
        style: TextStyle(
          fontSize: FontSizes.standard,
          height: 1.35,
          color: isMine
              ? DefaultColors.textOnPrimary
              : DefaultColors.textPrimary,
        ),
      ),
    );
  }

  Widget _buildError() {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        '$error\n${t('chatRetry')}',
        textAlign: TextAlign.end,
        style: const TextStyle(
          fontSize: FontSizes.small,
          color: DefaultColors.danger,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final body = Column(
      crossAxisAlignment: isMine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        if (senderName != null) _buildSender(),
        if (listing != null)
          ListingCardBubble(listing: listing!, onTap: onListingTap),
        if (listing != null && content != null) const SizedBox(height: 6),
        if (content != null) _buildText(),
        if (error != null)
          _buildError()
        else if (caption != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              caption!,
              style: const TextStyle(
                fontSize: FontSizes.small,
                color: DefaultColors.textHint,
              ),
            ),
          ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: Row(
        mainAxisAlignment: isMine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (avatar != null) ...[avatar!, const SizedBox(width: 8)],
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 290),
              child: GestureDetector(
                onTap: error != null ? onRetry : null,
                child: body,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
