import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/widgets/app_bottom_sheet.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/app_icon_picker.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/amenity/data/amenity_repository.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

class AmenityPickerSheet extends StatefulWidget {
  final List<String> selectedIds;
  final IAmenityRepository? repository;

  const AmenityPickerSheet({
    super.key,
    this.selectedIds = const [],
    this.repository,
  });

  /// Mở popup chọn tiện nghi có sẵn.
  /// Trả về danh sách tiện nghi được chọn (null nếu người dùng đóng sheet).
  static Future<List<AmenityModel>?> open(
    BuildContext context, {
    List<String> selectedIds = const [],
    IAmenityRepository? repository,
  }) {
    return AppBottomSheet.show<List<AmenityModel>>(
      context,
      title: t('roomAmenityPickerTitle'),
      heightFactor: 0.85,
      builder: (_) => AmenityPickerSheet(
        selectedIds: selectedIds,
        repository: repository,
      ),
    );
  }

  @override
  State<AmenityPickerSheet> createState() => _AmenityPickerSheetState();
}

class _AmenityPickerSheetState extends State<AmenityPickerSheet> {
  late final IAmenityRepository _repository =
      widget.repository ?? AmenityRepository();
  final TextEditingController _searchController = TextEditingController();

  List<AmenityModel> _amenities = const [];
  late Set<String> _selectedIds;
  bool _isLoading = true;
  bool _hasError = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _selectedIds = widget.selectedIds.toSet();
    _loadAmenities();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadAmenities() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final amenities = await _repository.getAmenities();
      if (!mounted) return;
      setState(() {
        _amenities = amenities;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _hasError = true;
      });
    }
  }

  List<AmenityModel> get _filteredAmenities {
    final normalized = FunctionHelper.stripDiacritics(_query)
        .toLowerCase()
        .trim();
    if (normalized.isEmpty) return _amenities;

    return _amenities.where((amenity) {
      final name = FunctionHelper.stripDiacritics(amenity.name).toLowerCase();
      final nameEn = FunctionHelper.stripDiacritics(amenity.nameEn ?? '')
          .toLowerCase();
      return name.contains(normalized) ||
          nameEn.contains(normalized) ||
          amenity.code.contains(normalized);
    }).toList();
  }

  void _toggle(AmenityModel amenity) {
    setState(() {
      if (_selectedIds.contains(amenity.id)) {
        _selectedIds.remove(amenity.id);
      } else {
        _selectedIds.add(amenity.id);
      }
    });
  }

  void _apply() {
    final selected = _amenities
        .where((amenity) => _selectedIds.contains(amenity.id))
        .toList();
    Navigator.of(context).pop(selected);
  }

  Widget _buildContent() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_hasError) {
      return AppEmptyState(
        title: t('roomAmenityLoadError'),
        icon: Icons.cloud_off_outlined,
        iconColor: DefaultColors.danger,
        action: AppButton(
          text: t('retry'),
          type: AppButtonType.outline,
          width: 160,
          height: 44,
          onPressed: _loadAmenities,
        ),
      );
    }

    final amenities = _filteredAmenities;
    if (amenities.isEmpty) {
      return AppEmptyState(
        title: t('roomAmenityEmptyCatalog'),
        icon: Icons.checklist_rtl_rounded,
      );
    }

    final languageCode = Localizations.localeOf(context).languageCode;
    final grouped = <AmenityCategory, List<AmenityModel>>{};
    for (final amenity in amenities) {
      grouped.putIfAbsent(amenity.category, () => []).add(amenity);
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      children: [
        for (final category in AmenityCategory.values)
          if (grouped[category] != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 6, left: 4),
              child: Text(
                t(category.labelKey),
                style: const TextStyle(
                  fontSize: FontSizes.small,
                  fontWeight: FontWeight.bold,
                  color: DefaultColors.textSecondary,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            for (final amenity in grouped[category]!)
              _buildAmenityTile(amenity, languageCode),
          ],
      ],
    );
  }

  Widget _buildAmenityTile(AmenityModel amenity, String languageCode) {
    final isSelected = _selectedIds.contains(amenity.id);

    return InkWell(
      onTap: () => _toggle(amenity),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Icon(
              AppIconCatalog.findByKey(amenity.icon) ??
                  Icons.check_circle_outline_rounded,
              size: 20,
              color: isSelected
                  ? DefaultColors.primary
                  : DefaultColors.textSecondary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                amenity.localizedName(languageCode),
                style: TextStyle(
                  fontSize: FontSizes.standard,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  color: DefaultColors.textPrimary,
                ),
              ),
            ),
            Checkbox(
              value: isSelected,
              activeColor: DefaultColors.primary,
              onChanged: (_) => _toggle(amenity),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: AppTextField(
            controller: _searchController,
            hintText: t('roomAmenitySearchHint'),
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: DefaultColors.textSecondary,
            ),
            dense: true,
            onChanged: (value) => setState(() => _query = value),
          ),
        ),
        Expanded(child: _buildContent()),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  t('roomAmenityCount', {'count': '${_selectedIds.length}'}),
                  style: const TextStyle(
                    fontSize: FontSizes.small,
                    color: DefaultColors.textSecondary,
                  ),
                ),
              ),
              SizedBox(
                width: 160,
                child: AppButton(
                  text: t('roomAmenityApply'),
                  onPressed: _apply,
                  height: 46,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
