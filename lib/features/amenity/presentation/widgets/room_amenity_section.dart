import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/validation/app_validators.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_icon_picker.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/amenity/data/amenity_repository.dart';
import 'package:roomee/features/amenity/presentation/widgets/amenity_copy_sheet.dart';
import 'package:roomee/features/amenity/presentation/widgets/amenity_picker_sheet.dart';
import 'package:roomee/features/room/data/room_repository.dart';

/// Section chọn tiện nghi trong form tạo/sửa phòng:
/// chọn tiện nghi có sẵn, sao chép từ phòng khác, và thêm "Tiện nghi khác".
class RoomAmenitySection extends StatefulWidget {
  final String workspaceId;

  /// Phòng đang sửa (bỏ khỏi danh sách nguồn khi sao chép).
  final String? roomId;
  final List<AmenityModel> amenities;
  final List<String> customAmenities;
  final ValueChanged<List<AmenityModel>> onAmenitiesChanged;
  final ValueChanged<List<String>> onCustomAmenitiesChanged;
  final IAmenityRepository? amenityRepository;
  final IRoomRepository? roomRepository;

  const RoomAmenitySection({
    super.key,
    required this.workspaceId,
    required this.amenities,
    required this.customAmenities,
    required this.onAmenitiesChanged,
    required this.onCustomAmenitiesChanged,
    this.roomId,
    this.amenityRepository,
    this.roomRepository,
  });

  @override
  State<RoomAmenitySection> createState() => _RoomAmenitySectionState();
}

class _RoomAmenitySectionState extends State<RoomAmenitySection> {
  final TextEditingController _customController = TextEditingController();

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  Future<void> _pickAvailableAmenities() async {
    final selected = await AmenityPickerSheet.open(
      context,
      selectedIds: widget.amenities.map((amenity) => amenity.id).toList(),
      repository: widget.amenityRepository,
    );

    if (selected != null) {
      widget.onAmenitiesChanged(selected);
    }
  }

  Future<void> _copyFromRoom() async {
    final room = await AmenityCopySheet.open(
      context,
      workspaceId: widget.workspaceId,
      excludeRoomId: widget.roomId,
      repository: widget.roomRepository,
    );

    if (room == null) return;

    widget.onAmenitiesChanged(room.amenities);
    widget.onCustomAmenitiesChanged(room.customAmenities);
    AppNotification.showSuccess(
      context,
      t('roomAmenityCopySuccess', {'code': room.displayName}),
    );
  }

  void _addCustomAmenity() {
    final name = _customController.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) return;

    if (name.length > ValidationConfig.amenityCustomNameMax) {
      AppNotification.showWarning(
        context,
        t('roomAmenityCustomTooLong', {
          'max': '${ValidationConfig.amenityCustomNameMax}',
        }),
      );
      return;
    }

    if (widget.customAmenities.length >= ValidationConfig.amenityCustomMax) {
      AppNotification.showWarning(
        context,
        t('roomAmenityCustomMax', {
          'max': '${ValidationConfig.amenityCustomMax}',
        }),
      );
      return;
    }

    final duplicated = widget.customAmenities.any(
      (item) => item.toLowerCase() == name.toLowerCase(),
    );
    if (duplicated) {
      AppNotification.showWarning(context, t('roomAmenityCustomDuplicate'));
      return;
    }

    widget.onCustomAmenitiesChanged([...widget.customAmenities, name]);
    _customController.clear();
  }

  void _removeCustomAmenity(int index) {
    final next = [...widget.customAmenities]..removeAt(index);
    widget.onCustomAmenitiesChanged(next);
  }

  Widget _buildChipList() {
    final languageCode = Localizations.localeOf(context).languageCode;

    if (widget.amenities.isEmpty && widget.customAmenities.isEmpty) {
      return Text(
        t('roomAmenityEmpty'),
        style: const TextStyle(
          fontSize: FontSizes.small,
          color: DefaultColors.textHint,
        ),
      );
    }

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final amenity in widget.amenities)
          AppBadge(
            text: amenity.localizedName(languageCode),
            icon:
                AppIconCatalog.findByKey(amenity.icon) ??
                Icons.check_circle_outline_rounded,
            textColor: DefaultColors.textPrimary,
            fontSize: FontSizes.small,
            borderRadius: 20,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          ),
        for (var index = 0; index < widget.customAmenities.length; index++)
          AppBadge(
            text: widget.customAmenities[index],
            icon: Icons.add_circle_outline_rounded,
            color: DefaultColors.primary,
            textColor: DefaultColors.textPrimary,
            fontSize: FontSizes.small,
            borderRadius: 20,
            padding: const EdgeInsets.only(
              left: 10,
              right: 6,
              top: 6,
              bottom: 6,
            ),
            onRemove: () => _removeCustomAmenity(index),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DefaultColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DefaultColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  t('roomAmenitiesTitle'),
                  style: const TextStyle(
                    fontSize: FontSizes.standard,
                    fontWeight: FontWeight.bold,
                    color: DefaultColors.primary,
                  ),
                ),
              ),
              Text(
                t('roomAmenityCount', {
                  'count':
                      '${widget.amenities.length + widget.customAmenities.length}',
                }),
                style: const TextStyle(
                  fontSize: FontSizes.small,
                  color: DefaultColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppButton(
            text: t('roomAmenityPickButton'),
            type: AppButtonType.outline,
            height: 44,
            fontSize: FontSizes.small,
            icon: const Icon(
              Icons.checklist_rtl_rounded,
              size: 18,
              color: DefaultColors.primary,
            ),
            onPressed: _pickAvailableAmenities,
          ),
          const SizedBox(height: 10),
          AppButton(
            text: t('roomAmenityCopyButton'),
            type: AppButtonType.outline,
            height: 44,
            fontSize: FontSizes.small,
            icon: const Icon(
              Icons.copy_all_rounded,
              size: 18,
              color: DefaultColors.primary,
            ),
            onPressed: _copyFromRoom,
          ),
          const SizedBox(height: 14),
          _buildChipList(),
          const SizedBox(height: 16),
          const Divider(height: 1, color: DefaultColors.border),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  t('roomAmenityCustomTitle'),
                  style: const TextStyle(
                    fontSize: FontSizes.small,
                    fontWeight: FontWeight.bold,
                    color: DefaultColors.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            t('roomAmenityCustomHint'),
            style: const TextStyle(
              fontSize: FontSizes.small,
              color: DefaultColors.textHint,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: AppTextField(
                  controller: _customController,
                  textInputAction: TextInputAction.done,
                  hintText: t('roomAmenityCustomPlaceholder'),
                  prefixIcon: const Icon(
                    Icons.add_circle_outline_rounded,
                    color: DefaultColors.textSecondary,
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 8),
              // 49 = chiều cao mặc định của AppTextField (không dense) để 2 bên bằng nhau.
              SizedBox(
                width: 92,
                child: AppButton(
                  text: t('roomAmenityCustomAdd'),
                  type: AppButtonType.primary,
                  height: 49,
                  borderRadius: 12,
                  fontSize: FontSizes.small,
                  onPressed: _customController.text.trim().isEmpty
                      ? null
                      : _addCustomAmenity,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
