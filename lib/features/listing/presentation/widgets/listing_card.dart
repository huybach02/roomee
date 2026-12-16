import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

class ListingCard extends StatelessWidget {
  final ListingModel listing;
  final VoidCallback? onTap;

  const ListingCard({super.key, required this.listing, this.onTap});

  Color _statusColor(ListingStatus status) {
    return switch (status) {
      ListingStatus.published => DefaultColors.success,
      ListingStatus.draft => DefaultColors.warning,
      ListingStatus.hidden => DefaultColors.disabled,
    };
  }

  @override
  Widget build(BuildContext context) {
    final title = listing.title?.trim() ?? '';

    return Container(
      decoration: BoxDecoration(
        color: DefaultColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DefaultColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppAvatar(
                  imageUrl: listing.coverImageUrl,
                  fallbackIcon: Icons.campaign_outlined,
                  color: DefaultColors.primary,
                  size: 72,
                  borderRadius: 14,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          AppBadge(
                            text: listing.room.code,
                            color: DefaultColors.primary,
                            uppercase: true,
                          ),
                          AppBadge(
                            text: t(listing.status.labelKey),
                            color: _statusColor(listing.status),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        title.isEmpty ? t('listingUntitled') : title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: FontSizes.standardUp,
                          fontWeight: FontWeight.bold,
                          color: title.isEmpty
                              ? DefaultColors.textHint
                              : DefaultColors.textPrimary,
                        ),
                      ),
                      if (listing.rentPrice > 0) ...[
                        const SizedBox(height: 6),
                        Text(
                          t('listingPricePerMonth', {
                            'price': FunctionHelper.formatCurrency(
                              listing.rentPrice,
                            ),
                          }),
                          style: const TextStyle(
                            fontSize: FontSizes.standard,
                            fontWeight: FontWeight.w600,
                            color: DefaultColors.secondary,
                          ),
                        ),
                      ],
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
