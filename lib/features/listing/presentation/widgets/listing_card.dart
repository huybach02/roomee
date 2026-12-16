import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_popup_menu.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

class ListingCard extends StatelessWidget {
  final ListingModel listing;
  final VoidCallback onTap;
  final VoidCallback? onEdit;

  final VoidCallback? onToggleStatus;
  final VoidCallback? onPush;
  final VoidCallback? onDelete;

  const ListingCard({
    super.key,
    required this.listing,
    required this.onTap,
    this.onEdit,
    this.onToggleStatus,
    this.onPush,
    this.onDelete,
  });

  String? get _notVisibleReason => switch (listing.displayState) {
    ListingDisplayState.roomUnavailable =>
      listing.room.status == RoomStatus.maintenance
          ? t('listingNotVisibleMaintenance')
          : t('listingNotVisibleOccupied'),
    ListingDisplayState.roomInactive => t('listingNotVisibleInactive'),
    ListingDisplayState.workspaceInactive => t('listingNotVisibleWorkspace'),
    _ => null,
  };

  String _timeAgo(DateTime time) {
    final elapsed = DateTime.now().difference(time);
    if (elapsed.inHours < 1) return t('timeAgoRecent');
    return elapsed.inDays < 1
        ? t('timeAgoHours', {'count': '${elapsed.inHours}'})
        : t('timeAgoDays', {'count': '${elapsed.inDays}'});
  }

  Widget _buildPushButton() {
    final wait =
        listing.nextPushAt?.difference(DateTime.now()) ?? Duration.zero;
    final canPush = wait <= Duration.zero;

    return AppButton(
      text: canPush
          ? t('listingPush')
          : t('listingPushAgainIn', {
              'count': '${(wait.inSeconds / 3600).ceil()}',
            }),
      type: AppButtonType.outline,
      height: 36,
      fontSize: FontSizes.small + 1,
      onPressed: canPush ? onPush : null,
    );
  }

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
    final notVisibleReason = _notVisibleReason;
    final isPublished = listing.status == ListingStatus.published;
    final isVisible = listing.displayState == ListingDisplayState.visible;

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
            padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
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
                      if (isVisible && listing.pushedAt != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          t('listingLastPushed', {
                            'time': _timeAgo(listing.pushedAt!),
                          }),
                          style: const TextStyle(
                            fontSize: FontSizes.small,
                            color: DefaultColors.textSecondary,
                          ),
                        ),
                      ],
                      if (isVisible && onPush != null) ...[
                        const SizedBox(height: 10),
                        _buildPushButton(),
                      ],
                      if (notVisibleReason != null) ...[
                        const SizedBox(height: 6),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.warning_amber_rounded,
                              size: 16,
                              color: DefaultColors.warning,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                notVisibleReason,
                                style: const TextStyle(
                                  fontSize: FontSizes.small,
                                  color: DefaultColors.warning,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                AppPopupMenu<String>(
                  items: [
                    AppMenuItem(
                      value: 'preview',
                      title: t('listingPreview'),
                      icon: Icons.visibility_outlined,
                      iconColor: DefaultColors.primary,
                      onTap: onTap,
                    ),
                    if (onEdit != null)
                      AppMenuItem(
                        value: 'edit',
                        title: t('actionEdit'),
                        icon: Icons.edit_outlined,
                        iconColor: DefaultColors.secondary,
                        onTap: onEdit,
                      ),
                    if (onToggleStatus != null &&
                        listing.status != ListingStatus.draft)
                      AppMenuItem(
                        value: 'status',
                        title: t(
                          isPublished ? 'listingHide' : 'listingRepublish',
                        ),
                        icon: isPublished
                            ? Icons.visibility_off_outlined
                            : Icons.campaign_outlined,
                        iconColor: DefaultColors.primary,
                        onTap: onToggleStatus,
                      ),
                    if (onDelete != null)
                      AppMenuItem(
                        value: 'delete',
                        title: t('actionDelete'),
                        icon: Icons.delete_outline_rounded,
                        isDanger: true,
                        onTap: onDelete,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
