import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/features/home/data/models/home_listing_model.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

class HomeListingCard extends StatelessWidget {
  final HomeListingModel item;
  final ListingViewMode viewMode;
  final VoidCallback? onTap;

  const HomeListingCard({
    super.key,
    required this.item,
    this.viewMode = ListingViewMode.vertical,
    this.onTap,
  });

  String get _priceText {
    if (item.rentPrice <= 0) return t('listingContactForPrice');
    return t('listingPricePerMonth', {
      'price': FunctionHelper.formatCurrency(item.rentPrice),
    });
  }

  String get _titleText {
    final title = item.title?.trim() ?? '';
    return title.isEmpty ? t('listingUntitled') : title;
  }

  String _areaText(double area) =>
      t('roomAreaValue', {'area': area.toStringAsFixed(area % 1 == 0 ? 0 : 1)});

  String get _specsText {
    final parts = <String>[
      if (item.area != null && item.area! > 0) _areaText(item.area!),
      t('roomOccupantsValue', {'count': '${item.maxOccupants}'}),
    ];
    return parts.join(' · ');
  }

  String get _locationText => [
    item.ward?.fullName ?? '',
    item.province?.fullName ?? '',
  ].where((part) => part.isNotEmpty).join(', ');

  String get _horizontalMetaText => [
    if (item.area != null && item.area! > 0) _areaText(item.area!),
    t('roomOccupantsValue', {'count': '${item.maxOccupants}'}),
    if ((item.ward?.fullName ?? '').isNotEmpty) item.ward!.fullName,
  ].join(' · ');

  bool get _isAvailableNow {
    final date = item.availableFrom;
    if (date == null) return true;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final availableDate = DateTime(date.year, date.month, date.day);
    return !availableDate.isAfter(today);
  }

  String _availabilityText({required bool compact}) {
    if (_isAvailableNow) {
      return t(compact ? 'homeAvailableNowShort' : 'listingAvailableNow');
    }
    return t('listingAvailableFromDate', {
      'date': FunctionHelper.formatDate(item.availableFrom),
    });
  }

  String? get _timeAgoText {
    final pushedAt = item.pushedAt;
    if (pushedAt == null) return null;
    final diff = DateTime.now().difference(pushedAt);
    if (diff.isNegative || diff.inMinutes < 60) return t('timeAgoRecent');
    if (diff.inHours < 24) {
      return t('timeAgoHours', {'count': '${diff.inHours}'});
    }
    return t('timeAgoDays', {'count': '${diff.inDays}'});
  }

  String _workspaceTypeLabel(WorkspaceType type) => switch (type) {
    WorkspaceType.rentedRoom => t('homeWorkspaceTypeRentedRoom'),
    WorkspaceType.apartmentMiniHouse => t('homeWorkspaceTypeApartment'),
    WorkspaceType.dormitory => t('homeWorkspaceTypeDormitory'),
  };

  Widget _availabilityBadge({required bool compact}) {
    final color = _isAvailableNow ? DefaultColors.success : DefaultColors.info;
    return AppBadge(
      text: _availabilityText(compact: compact),
      color: color,
      backgroundColor: DefaultColors.white,
      borderColor: color,
    );
  }

  Widget _genderBadge() {
    return AppBadge(
      text: t(item.genderPreference.labelKey),
      color: DefaultColors.secondary,
    );
  }

  Widget _imageCountBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '1/${item.imageCount}',
        style: const TextStyle(
          color: DefaultColors.white,
          fontSize: FontSizes.small - 1,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildImage() {
    final url = item.coverImageUrl?.trim() ?? '';
    final placeholder = Container(
      color: DefaultColors.background,
      alignment: Alignment.center,
      child: const Icon(
        Icons.image_outlined,
        color: DefaultColors.textHint,
        size: 36,
      ),
    );

    if (url.isEmpty) return placeholder;

    return Image.network(
      url,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => Container(
        color: DefaultColors.background,
        alignment: Alignment.center,
        child: const Icon(
          Icons.broken_image_outlined,
          color: DefaultColors.textHint,
          size: 36,
        ),
      ),
      loadingBuilder: (context, child, loadingProgress) =>
          loadingProgress == null ? child : placeholder,
    );
  }

  Widget _buildVertical() {
    final location = _locationText;
    final timeAgo = _timeAgoText;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 16 / 9,
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildImage(),
              Positioned(
                top: 10,
                left: 10,
                child: _availabilityBadge(compact: false),
              ),
              if (item.imageCount > 1)
                Positioned(bottom: 10, right: 10, child: _imageCountBadge()),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      _priceText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: FontSizes.standardUp,
                        fontWeight: FontWeight.bold,
                        color: DefaultColors.secondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _specsText,
                    style: const TextStyle(
                      fontSize: FontSizes.small,
                      color: DefaultColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                _titleText,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: FontSizes.standard,
                  fontWeight: FontWeight.w600,
                  color: DefaultColors.textPrimary,
                  height: 1.35,
                ),
              ),
              if (location.isNotEmpty) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 15,
                      color: DefaultColors.textSecondary,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: FontSizes.small,
                          color: DefaultColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  AppBadge(
                    text: _workspaceTypeLabel(item.workspaceType),
                    color: DefaultColors.primary,
                  ),
                  if (item.genderPreference != ListingGenderPreference.any) ...[
                    const SizedBox(width: 6),
                    _genderBadge(),
                  ],
                  const Spacer(),
                  if (timeAgo != null)
                    Text(
                      timeAgo,
                      style: const TextStyle(
                        fontSize: FontSizes.small,
                        color: DefaultColors.textHint,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHorizontal() {
    final timeAgo = _timeAgoText;

    return Padding(
      padding: const EdgeInsets.all(10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 104,
            height: 104,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _buildImage(),
                  if (item.imageCount > 1)
                    Positioned(bottom: 6, right: 6, child: _imageCountBadge()),
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _priceText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: FontSizes.standardUp,
                    fontWeight: FontWeight.bold,
                    color: DefaultColors.secondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _titleText,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: FontSizes.standard,
                    fontWeight: FontWeight.w600,
                    color: DefaultColors.textPrimary,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _horizontalMetaText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: FontSizes.small,
                    color: DefaultColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: _availabilityBadge(compact: true),
                            ),
                          ),
                          if (item.genderPreference !=
                              ListingGenderPreference.any) ...[
                            const SizedBox(width: 6),
                            _genderBadge(),
                          ],
                        ],
                      ),
                    ),
                    if (timeAgo != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        timeAgo,
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: FontSizes.small,
                          color: DefaultColors.textHint,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: DefaultColors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: DefaultColors.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: viewMode == ListingViewMode.vertical
              ? _buildVertical()
              : _buildHorizontal(),
        ),
      ),
    );
  }
}
