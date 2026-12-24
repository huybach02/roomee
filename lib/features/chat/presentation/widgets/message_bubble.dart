import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/features/chat/chat_formatter.dart';
import 'package:roomee/core/models/chat_message_model.dart';
import 'package:roomee/features/chat/presentation/widgets/listing_card_bubble.dart';

/// Bong bóng tin nhắn: tin của mình nằm bên phải, của phía còn lại nằm bên trái kèm [avatar].
class MessageBubble extends StatelessWidget {
  final bool isMine;
  final String? content;
  final List<ChatMentionModel> mentions;
  final ListingCardModel? listing;
  final List<ImageProvider> images;
  final String? senderName;
  final bool isOwner;
  final Widget? avatar;

  /// Dòng nhỏ dưới bong bóng: giờ gửi hoặc trạng thái đang gửi.
  final String? caption;

  /// Khác null thì tin gửi lỗi, chạm vào để gửi lại.
  final String? error;
  final VoidCallback? onRetry;
  final VoidCallback? onListingTap;
  final ValueChanged<int>? onImageTap;

  /// Khung trích tin được trả lời.
  final Widget? quote;

  /// Khác null thì vuốt sang phải để trả lời.
  final VoidCallback? onReply;

  /// Nhấn giữ tin; nhận vị trí trên màn hình và chính phần nội dung tin để vẽ lại.
  final void Function(Rect rect, Widget bubble)? onLongPress;

  /// Ghi chú nội bộ: cả tin nằm trên nền vàng, có nhãn ổ khoá.
  final bool isInternal;

  /// Đã thu hồi: chỉ hiện dòng thông báo thay cho nội dung.
  final bool isRecalled;

  /// Emoji của từng người đã thả.
  final List<String> reactions;
  final VoidCallback? onReactionsTap;

  const MessageBubble({
    super.key,
    required this.isMine,
    this.content,
    this.mentions = const [],
    this.listing,
    this.images = const [],
    this.senderName,
    this.isOwner = false,
    this.avatar,
    this.caption,
    this.error,
    this.onRetry,
    this.onListingTap,
    this.onImageTap,
    this.quote,
    this.onReply,
    this.onLongPress,
    this.isInternal = false,
    this.isRecalled = false,
    this.reactions = const [],
    this.onReactionsTap,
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

  /// Kích thước cố định để danh sách không bị giật khi ảnh tải xong.
  Widget _buildImages() {
    const width = 240.0;
    const spacing = 4.0;
    final columns = switch (images.length) {
      1 => 1,
      2 || 4 => 2,
      _ => 3,
    };
    final size = (width - spacing * (columns - 1)) / columns;
    const placeholder = ColoredBox(
      color: DefaultColors.background,
      child: Icon(Icons.broken_image_outlined, color: DefaultColors.textHint),
    );

    return SizedBox(
      width: width,
      child: Wrap(
        spacing: spacing,
        runSpacing: spacing,
        alignment: isMine ? WrapAlignment.end : WrapAlignment.start,
        children: [
          for (final (index, image) in images.indexed)
            GestureDetector(
              onTap: onImageTap != null ? () => onImageTap!(index) : null,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: size,
                  height: size,
                  color: DefaultColors.background,
                  child: Image(
                    image: image,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => placeholder,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildText() {
    return Container(
      padding: isInternal
          ? null
          : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: isInternal
          ? null
          : BoxDecoration(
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
          color: isMine && !isInternal
              ? DefaultColors.textOnPrimary
              : DefaultColors.textPrimary,
        ),
      ),
    );
  }

  Widget _buildNote(List<Widget> parts) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: DefaultColors.note,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DefaultColors.warning.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 14,
                color: DefaultColors.warning,
              ),
              const SizedBox(width: 4),
              Flexible(
                child: Text(
                  t('chatNote'),
                  style: const TextStyle(
                    fontSize: FontSizes.small,
                    fontWeight: FontWeight.w600,
                    color: DefaultColors.warning,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ...parts,
        ],
      ),
    );
  }

  /// Mỗi loại emoji hiện một lần, kèm tổng số người thả.
  Widget _buildReactions() {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Material(
        color: DefaultColors.white,
        shape: const StadiumBorder(
          side: BorderSide(color: DefaultColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onReactionsTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            child: Text(
              [
                reactions.toSet().join(),
                if (reactions.length > 1) '${reactions.length}',
              ].join(' '),
              style: const TextStyle(
                fontSize: FontSizes.small,
                color: DefaultColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRecalled() {
    return Container(
      padding: isInternal
          ? null
          : const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: isInternal
          ? null
          : BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: DefaultColors.border),
            ),
      child: Text(
        t('chatRecalled'),
        style: const TextStyle(
          fontSize: FontSizes.standard,
          fontStyle: FontStyle.italic,
          color: DefaultColors.textHint,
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
    final parts = [
      if (isRecalled) _buildRecalled(),
      if (quote != null) ...[quote!, const SizedBox(height: 4)],
      if (listing != null)
        ListingCardBubble(listing: listing!, onTap: onListingTap),
      if (listing != null && (images.isNotEmpty || content != null))
        const SizedBox(height: 6),
      if (images.isNotEmpty) _buildImages(),
      if (images.isNotEmpty && content != null) const SizedBox(height: 6),
      if (content != null) _buildText(),
    ];
    final body = Column(
      crossAxisAlignment: isMine
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        if (senderName != null) _buildSender(),
        if (isInternal) _buildNote(parts) else ...parts,
        if (reactions.isNotEmpty) _buildReactions(),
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

    final row = Padding(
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
              child: Builder(
                builder: (context) => GestureDetector(
                  onTap: error != null ? onRetry : null,
                  onLongPress: onLongPress != null
                      ? () {
                          final box = context.findRenderObject()! as RenderBox;
                          onLongPress!(
                            box.localToGlobal(Offset.zero) & box.size,
                            body,
                          );
                        }
                      : null,
                  child: body,
                ),
              ),
            ),
          ),
        ],
      ),
    );
    if (onReply == null) return row;

    return Dismissible(
      key: const ValueKey('reply'),
      direction: DismissDirection.startToEnd,
      dismissThresholds: const {DismissDirection.startToEnd: 0.2},
      // Chỉ mượn thao tác vuốt, tin luôn trượt về chỗ cũ.
      confirmDismiss: (_) async {
        onReply!();
        return false;
      },
      background: const Align(
        alignment: Alignment.centerLeft,
        child: Padding(
          padding: EdgeInsets.only(left: 16),
          child: Icon(Icons.reply_rounded, color: DefaultColors.secondary),
        ),
      ),
      child: row,
    );
  }
}
