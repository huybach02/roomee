import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_icon_picker.dart';
import 'package:roomee/core/widgets/app_image_picker.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_model.dart';
import 'package:roomee/utils/function_helper.dart';

/// Giao diện duy nhất của nội dung tin đăng, dùng cho cả Xem trước và Trang chủ.
/// Không truyền [onCall] / [onZalo] / [onMessage] thì nút liên hệ bị tắt.
class ListingDetailView extends StatelessWidget {
  final ListingDetailModel detail;
  final VoidCallback? onCall;
  final VoidCallback? onZalo;
  final VoidCallback? onMessage;

  const ListingDetailView({
    super.key,
    required this.detail,
    this.onCall,
    this.onZalo,
    this.onMessage,
  });

  String _price(int amount, String Function(String) format) => amount > 0
      ? format(FunctionHelper.formatCurrency(amount))
      : t('listingContactForPrice');

  String get _availableLabel {
    final date = detail.availableFrom;
    return date != null && date.isAfter(DateTime.now())
        ? t('listingAvailableFromDate', {
            'date': FunctionHelper.formatDate(date),
          })
        : t('listingAvailableNow');
  }

  Widget _buildIconText(
    IconData icon,
    String text, {
    Color color = DefaultColors.textSecondary,
  }) {
    return Text.rich(
      TextSpan(
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Icon(icon, size: 18, color: color),
            ),
          ),
          TextSpan(text: text),
        ],
      ),
      style: TextStyle(fontSize: FontSizes.standard, color: color),
    );
  }

  Widget _buildSummary() {
    final room = detail.room;
    final area = room.area ?? 0;
    final title = detail.title ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _price(
            detail.rentPrice,
            (price) => t('listingPricePerMonth', {'price': price}),
          ),
          style: const TextStyle(
            fontSize: FontSizes.medium,
            fontWeight: FontWeight.bold,
            color: DefaultColors.secondary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          title.isEmpty ? t('listingUntitled') : title,
          style: TextStyle(
            fontSize: FontSizes.medium,
            fontWeight: FontWeight.bold,
            color: title.isEmpty
                ? DefaultColors.textHint
                : DefaultColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        _buildIconText(
          Icons.location_on_outlined,
          detail.workspace.fullAddress,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            if (area > 0)
              _buildIconText(
                Icons.square_foot_rounded,
                t('roomAreaValue', {
                  'area': area.toStringAsFixed(area % 1 == 0 ? 0 : 1),
                }),
              ),
            _buildIconText(
              Icons.people_outline_rounded,
              t('roomOccupantsValue', {'count': '${room.maxOccupants}'}),
            ),
            if (room.floor != null)
              _buildIconText(
                Icons.stairs_outlined,
                t('roomFloorValue', {'floor': '${room.floor}'}),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _buildIconText(
          Icons.event_available_outlined,
          _availableLabel,
          color: DefaultColors.success,
        ),
        const SizedBox(height: 12),
        _buildInfoRow(
          t('fields.deposit'),
          _price(detail.deposit, (price) => price),
        ),
        if (detail.minLeaseMonths != null)
          _buildInfoRow(
            t('listingMinLeaseLabel'),
            t('listingMinLeaseValue', {'count': '${detail.minLeaseMonths}'}),
          ),
        _buildInfoRow(
          t('fields.listingGender'),
          t(detail.genderPreference.labelKey),
        ),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: FontSizes.standard,
                color: DefaultColors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontSize: FontSizes.standard,
                fontWeight: FontWeight.w600,
                color: DefaultColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSection(String title, Widget child) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 33, color: DefaultColors.divider),
        Text(
          title,
          style: const TextStyle(
            fontSize: FontSizes.standardUp,
            fontWeight: FontWeight.bold,
            color: DefaultColors.primary,
          ),
        ),
        const SizedBox(height: 12),
        child,
      ],
    );
  }

  Widget _buildAmenities(String languageCode) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final (text, icon) in [
          for (final amenity in detail.room.amenities)
            (
              amenity.localizedName(languageCode),
              AppIconCatalog.findByKey(amenity.icon) ??
                  Icons.check_circle_outline_rounded,
            ),
          for (final name in detail.room.customAmenities)
            (name, Icons.check_circle_outline_rounded),
        ])
          AppBadge(
            text: text,
            icon: icon,
            textColor: DefaultColors.textPrimary,
            fontSize: FontSizes.small,
            borderRadius: 20,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          ),
      ],
    );
  }

  Widget _buildWorkspace() {
    final workspace = detail.workspace;

    return Row(
      children: [
        AppAvatar(
          imageUrl: workspace.images.firstOrNull?.url,
          iconKey: workspace.icon,
          colorHex: workspace.color,
          fallbackIcon: workspace.type.defaultIcon,
          size: 36,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                workspace.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: FontSizes.standard,
                  fontWeight: FontWeight.bold,
                  color: DefaultColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${workspace.contactName} · ${workspace.contactPhone}',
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
      ],
    );
  }

  Widget _buildParagraph(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: FontSizes.standard,
        height: 1.5,
        color: DefaultColors.textPrimary,
      ),
    );
  }

  Widget _buildContactBar() {
    final hasZalo = detail.workspace.contactZalo?.trim().isNotEmpty ?? false;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: const BoxDecoration(
        color: DefaultColors.white,
        border: Border(top: BorderSide(color: DefaultColors.divider)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildWorkspace(),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  text: t('listingCall'),
                  height: 40,
                  fontSize: FontSizes.small,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  icon: Icon(
                    Icons.phone_outlined,
                    size: 16,
                    color: onCall == null
                        ? DefaultColors.disabled
                        : DefaultColors.white,
                  ),
                  onPressed: onCall,
                ),
              ),
              if (hasZalo) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: AppButton(
                    text: 'Zalo',
                    type: AppButtonType.outline,
                    height: 40,
                    fontSize: FontSizes.small,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    icon: Icon(
                      Icons.chat_outlined,
                      size: 16,
                      color: onZalo == null
                          ? DefaultColors.disabled
                          : DefaultColors.primary,
                    ),
                    onPressed: onZalo,
                  ),
                ),
              ],
              const SizedBox(width: 8),
              Expanded(
                child: AppButton(
                  text: t('listingMessage'),
                  type: AppButtonType.outline,
                  height: 40,
                  fontSize: FontSizes.small,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  icon: Icon(
                    Icons.sms_outlined,
                    size: 16,
                    color: onMessage == null
                        ? DefaultColors.disabled
                        : DefaultColors.primary,
                  ),
                  onPressed: onMessage,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final description = detail.description ?? '';
    final room = detail.room;

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ListingGallery(images: detail.images),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildSummary(),
                      if (room.amenities.isNotEmpty ||
                          room.customAmenities.isNotEmpty)
                        _buildSection(
                          t('roomAmenitiesTitle'),
                          _buildAmenities(
                            Localizations.localeOf(context).languageCode,
                          ),
                        ),
                      if (detail.serviceFees.isNotEmpty)
                        _buildSection(
                          t('serviceFeeTitle'),
                          Column(
                            children: [
                              for (final fee in detail.serviceFees)
                                _buildInfoRow(
                                  fee.name,
                                  _price(
                                    fee.price,
                                    (_) => ServiceFeeModel.formatPricePreview(
                                      chargeType: fee.chargeType,
                                      unit: fee.unit,
                                      price: fee.price,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      if (description.isNotEmpty)
                        _buildSection(
                          t('fields.listingDescription'),
                          _buildParagraph(description),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        _buildContactBar(),
      ],
    );
  }
}

class _ListingGallery extends StatefulWidget {
  final List<ImageModel> images;

  const _ListingGallery({required this.images});

  @override
  State<_ListingGallery> createState() => _ListingGalleryState();
}

class _ListingGalleryState extends State<_ListingGallery> {
  int _index = 0;

  Widget _buildPlaceholder(IconData icon) {
    return Container(
      color: DefaultColors.background,
      alignment: Alignment.center,
      child: Icon(icon, size: 48, color: DefaultColors.textHint),
    );
  }

  @override
  Widget build(BuildContext context) {
    final images = widget.images;

    return AspectRatio(
      aspectRatio: 4 / 3,
      child: images.isEmpty
          ? _buildPlaceholder(Icons.image_outlined)
          : Stack(
              fit: StackFit.expand,
              children: [
                PageView.builder(
                  itemCount: images.length,
                  onPageChanged: (index) => setState(() => _index = index),
                  itemBuilder: (context, index) => GestureDetector(
                    onTap: () => AppImagePicker.showImagePreview(
                      context,
                      imageUrl: images[index].url,
                    ),
                    child: Image.network(
                      images[index].url,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          _buildPlaceholder(Icons.broken_image_outlined),
                    ),
                  ),
                ),
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.65),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${_index + 1}/${images.length}',
                      style: const TextStyle(
                        fontSize: FontSizes.small,
                        fontWeight: FontWeight.w600,
                        color: DefaultColors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
