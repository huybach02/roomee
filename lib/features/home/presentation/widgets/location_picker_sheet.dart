import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/widgets/app_bottom_sheet.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/features/general/data/general_repository.dart';

class LocationSelection {
  final ProvinceModel? province;
  final WardModel? ward;

  const LocationSelection({this.province, this.ward});
}

class LocationPickerSheet extends StatefulWidget {
  final ProvinceModel? selectedProvince;
  final WardModel? selectedWard;
  final IGeneralRepository? repository;

  const LocationPickerSheet({
    super.key,
    this.selectedProvince,
    this.selectedWard,
    this.repository,
  });

  static Future<LocationSelection?> show(
    BuildContext context, {
    ProvinceModel? selectedProvince,
    WardModel? selectedWard,
    IGeneralRepository? repository,
  }) {
    return AppBottomSheet.show<LocationSelection>(
      context,
      title: t('homeSelectLocationTitle'),
      heightFactor: 0.78,
      builder: (_) => LocationPickerSheet(
        selectedProvince: selectedProvince,
        selectedWard: selectedWard,
        repository: repository,
      ),
    );
  }

  @override
  State<LocationPickerSheet> createState() => _LocationPickerSheetState();
}

class _LocationPickerSheetState extends State<LocationPickerSheet> {
  late final IGeneralRepository _repository =
      widget.repository ?? GeneralRepository();

  List<ProvinceModel> _provinces = [];
  List<WardModel> _wards = [];
  ProvinceModel? _selectedProvince;
  WardModel? _selectedWard;
  bool _choosingWard = false;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedProvince = widget.selectedProvince;
    _selectedWard = widget.selectedWard;
    _loadProvinces();
  }

  String _errorText(Object error) =>
      error is ApiException ? error.message : t('errors.invalidServerResponse');

  Future<void> _loadProvinces() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final provinces = await _repository.getProvinces();
      if (!mounted) return;
      setState(() {
        _provinces = provinces;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = _errorText(error);
      });
    }
  }

  Future<void> _chooseProvince(ProvinceModel province) async {
    setState(() {
      _choosingWard = true;
      _selectedProvince = province;
      _selectedWard = null;
      _wards = [];
      _isLoading = true;
      _error = null;
    });
    try {
      final wards = await _repository.getWardsByProvince(province.id);
      if (!mounted) return;
      setState(() {
        _wards = wards;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _error = _errorText(error);
      });
    }
  }

  void _backToProvinces() {
    setState(() {
      _choosingWard = false;
      _wards = [];
      _error = null;
    });
  }

  Widget _optionTile({
    required String title,
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    return ListTile(
      dense: true,
      leading: icon == null ? null : Icon(icon, color: DefaultColors.primary),
      title: Text(
        title,
        style: TextStyle(
          fontSize: FontSizes.standard,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: selected ? DefaultColors.primary : DefaultColors.textPrimary,
        ),
      ),
      trailing: selected
          ? const Icon(
              Icons.check_circle_rounded,
              size: 20,
              color: DefaultColors.primary,
            )
          : null,
      onTap: onTap,
    );
  }

  Widget _buildProvinceBody() {
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        _optionTile(
          icon: Icons.public_rounded,
          title: t('homeAllLocations'),
          selected: _selectedProvince == null && _selectedWard == null,
          onTap: () => Navigator.of(context).pop(const LocationSelection()),
        ),
        const Divider(height: 1, indent: 16, color: DefaultColors.divider),
        ..._provinces.map(
          (province) => _optionTile(
            title: province.fullName,
            selected: _selectedProvince?.id == province.id,
            onTap: () => _chooseProvince(province),
          ),
        ),
      ],
    );
  }

  Widget _buildWardBody() {
    final province = _selectedProvince;
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        _optionTile(
          icon: Icons.layers_outlined,
          title: t('homeAllWards'),
          selected: _selectedWard == null,
          onTap: () =>
              Navigator.of(context).pop(LocationSelection(province: province)),
        ),
        const Divider(height: 1, indent: 16, color: DefaultColors.divider),
        ..._wards.map(
          (ward) => _optionTile(
            title: ward.fullName,
            selected: _selectedWard?.id == ward.id,
            onTap: () =>
                Navigator.of(context)
                    .pop(LocationSelection(province: province, ward: ward)),
          ),
        ),
      ],
    );
  }

  Widget _buildHeader() {
    if (!_choosingWard) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
        child: Text(
          t('fields.province'),
          style: const TextStyle(
            fontSize: FontSizes.small + 1,
            fontWeight: FontWeight.bold,
            color: DefaultColors.textSecondary,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 16, 10),
      child: Row(
        children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 18,
              color: DefaultColors.primary,
            ),
            onPressed: _backToProvinces,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  t('fields.ward'),
                  style: const TextStyle(
                    fontSize: FontSizes.small,
                    fontWeight: FontWeight.bold,
                    color: DefaultColors.textSecondary,
                  ),
                ),
                Text(
                  _selectedProvince?.fullName ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: FontSizes.standard,
                    fontWeight: FontWeight.w700,
                    color: DefaultColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: DefaultColors.primary),
      );
    }

    if (_error != null) {
      return AppEmptyState(
        icon: Icons.error_outline_rounded,
        iconColor: DefaultColors.danger,
        title: _error!,
        action: SizedBox(
          width: 140,
          child: AppButton(
            text: t('retry'),
            type: AppButtonType.outline,
            onPressed: () {
              if (_choosingWard && _selectedProvince != null) {
                _chooseProvince(_selectedProvince!);
              } else {
                _loadProvinces();
              }
            },
          ),
        ),
      );
    }

    if (_choosingWard) return _buildWardBody();
    return _buildProvinceBody();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(),
        const Divider(height: 1, color: DefaultColors.border),
        Expanded(child: _buildContent()),
      ],
    );
  }
}
