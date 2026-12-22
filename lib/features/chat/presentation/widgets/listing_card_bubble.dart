import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/features/chat/data/models/chat_message_model.dart';
import 'package:roomee/utils/function_helper.dart';

/// Thẻ tin đăng, dùng trong danh sách tin nhắn và phía trên ô nhập.
class ListingCardBubble extends StatelessWidget {
  final ListingCardModel listing;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  const ListingCardBubble({
    super.key,
    required this.listing,
    this.onTap,
    this.onRemove,
  });

  Widget _buildImage() {
    const size = 56.0;
    final placeholder = Container(
      width: size,
      height: size,
      color: DefaultColors.background,
      alignment: Alignment.center,
      child: const Icon(Icons.image_outlined, color: DefaultColors.textHint),
    );
    final url = listing.coverImageUrl?.trim() ?? '';

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: url.isEmpty
          ? placeholder
          : Image.network(
              url,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => placeholder,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = listing.title?.trim() ?? '';
    final area = listing.area;
    final details = [
      FunctionHelper.formatCurrency(listing.rentPrice),
      if (area != null) '${FunctionHelper.formatNumber(area)} m²',
    ].join(' · ');

    return Material(
      color: DefaultColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: DefaultColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              _buildImage(),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title.isEmpty ? t('chatListingCard') : title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: FontSizes.standard,
                        fontWeight: FontWeight.w600,
                        color: DefaultColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      details,
                      style: const TextStyle(
                        fontSize: FontSizes.small,
                        fontWeight: FontWeight.w600,
                        color: DefaultColors.secondary,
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
