import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/screens/loading_screen.dart';
import 'package:roomee/core/validation/app_validators.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_bottom_sheet.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_date_picker_field.dart';
import 'package:roomee/core/widgets/app_dropdown_field.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/core/widgets/app_segmented_select.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/auth/data/auth_dto.dart';
import 'package:roomee/features/auth/data/auth_repository.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/general/data/general_repository.dart';
import 'package:roomee/features/general/presentation/bloc/general_bloc.dart';
import 'package:roomee/utils/constanst.dart';

class ProfileEditScreen extends StatefulWidget {
  final IAuthRepository? authRepository;
  final IImageUploadRepository? imageUploadRepository;
  final ImagePicker? imagePicker;

  const ProfileEditScreen({
    super.key,
    this.authRepository,
    this.imageUploadRepository,
    this.imagePicker,
  });

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final IAuthRepository _authRepository;
  late final IImageUploadRepository _imageUploadRepository;
  late final ImagePicker _imagePicker;

  late final TextEditingController _emailController;
  late final TextEditingController _fullNameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _dobController;
  late final TextEditingController _bioController;

  late Gender _selectedGender;
  DateTime? _selectedBirthday;
  ProvinceModel? _selectedProvince;
  WardModel? _selectedWard;

  String? _initialAvatarUrl;
  File? _pickedAvatarFile;
  String? _uploadedAvatarPath;
  bool _removeAvatar = false;
  bool _isUploadingAvatar = false;
  bool _isSaving = false;
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  @override
  void initState() {
    super.initState();
    _authRepository = widget.authRepository ?? AuthRepository();
    _imageUploadRepository = widget.imageUploadRepository ?? GeneralRepository();
    _imagePicker = widget.imagePicker ?? ImagePicker();

    final authState = context.read<AuthBloc>().state;
    final user = authState is Authenticated ? authState.user : null;

    _emailController = TextEditingController(text: user?.email ?? '');
    _fullNameController = TextEditingController(text: user?.fullName ?? '');
    _phoneController = TextEditingController(text: user?.phoneNumber ?? '');
    _dobController = TextEditingController();
    _bioController = TextEditingController(text: user?.bio ?? '');

    _selectedGender = user?.gender ?? Gender.male;
    _selectedBirthday = user?.birthday;
    _selectedProvince = user?.province;
    _selectedWard = user?.ward;
    _initialAvatarUrl = user?.avatarUrl;

    _loadLocationData(user);
  }

  void _loadLocationData(UserModel? user) {
    try {
      final generalBloc = context.read<GeneralBloc>();
      generalBloc.add(const GeneralProvincesLoadEvent());
      final provinceId = user?.provinceId ?? user?.province?.id;
      if (provinceId != null && provinceId > 0) {
        generalBloc.add(GeneralWardsLoadEvent(provinceId));
      }
    } on ProviderNotFoundException {
      // Cho phép chạy độc lập trong widget test không cung cấp GeneralBloc
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _fullNameController.dispose();
    _phoneController.dispose();
    _dobController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  bool get _hasVisibleAvatar =>
      !_removeAvatar &&
      (_pickedAvatarFile != null ||
          (_initialAvatarUrl != null && _initialAvatarUrl!.trim().isNotEmpty));

  Future<void> _showAvatarOptions() async {
    if (_isUploadingAvatar || _isSaving) return;

    final action = await AppBottomSheet.show<String>(
      context,
      title: t('profileAvatarTitle'),
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _AvatarActionTile(
                icon: Icons.photo_library_outlined,
                title: t('imagePickerGallery'),
                onTap: () => Navigator.of(sheetContext).pop('gallery'),
              ),
              const SizedBox(height: 8),
              _AvatarActionTile(
                icon: Icons.camera_alt_outlined,
                title: t('imagePickerCamera'),
                onTap: () => Navigator.of(sheetContext).pop('camera'),
              ),
              if (_hasVisibleAvatar) ...[
                const SizedBox(height: 8),
                _AvatarActionTile(
                  icon: Icons.delete_outline_rounded,
                  title: t('profileRemoveAvatar'),
                  isDanger: true,
                  onTap: () => Navigator.of(sheetContext).pop('remove'),
                ),
              ],
            ],
          ),
        );
      },
    );

    if (!mounted || action == null) return;

    if (action == 'remove') {
      setState(() {
        _pickedAvatarFile = null;
        _uploadedAvatarPath = null;
        _removeAvatar = true;
      });
      return;
    }

    final source =
        action == 'camera' ? ImageSource.camera : ImageSource.gallery;
    await _pickAndUploadAvatar(source);
  }

  Future<void> _pickAndUploadAvatar(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;

      final file = File(picked.path);
      final previousFile = _pickedAvatarFile;
      final previousPath = _uploadedAvatarPath;
      final previousRemove = _removeAvatar;

      setState(() {
        _pickedAvatarFile = file;
        _removeAvatar = false;
        _isUploadingAvatar = true;
      });

      try {
        final uploaded = await _imageUploadRepository.uploadImages([file]);
        if (!mounted) return;
        if (uploaded.isEmpty) {
          throw ServerException(message: t('errors.invalidServerResponse'));
        }
        setState(() {
          _uploadedAvatarPath = uploaded.first.path;
          _isUploadingAvatar = false;
        });
      } on ApiException catch (e) {
        if (!mounted) return;
        setState(() {
          _pickedAvatarFile = previousFile;
          _uploadedAvatarPath = previousPath;
          _removeAvatar = previousRemove;
          _isUploadingAvatar = false;
        });
        AppNotification.showError(context, e.message);
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _pickedAvatarFile = previousFile;
          _uploadedAvatarPath = previousPath;
          _removeAvatar = previousRemove;
          _isUploadingAvatar = false;
        });
        AppNotification.showError(context, t('errors.unexpected'));
      }
    } catch (_) {
      if (mounted) {
        AppNotification.showError(context, t('errors.unexpected'));
      }
    }
  }

  Future<void> _submit() async {
    if (_isUploadingAvatar) {
      AppNotification.showWarning(context, t('imagePickerWaitingUpload'));
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      setState(() {
        _autovalidateMode = AutovalidateMode.onUserInteraction;
      });
      return;
    }

    setState(() => _isSaving = true);

    try {
      final updatedUser = await _authRepository.updateProfile(
        UpdateProfileRequest(
          fullName: _fullNameController.text.trim(),
          phoneNumber: _phoneController.text.trim(),
          avatarImagePath: _uploadedAvatarPath,
          removeAvatar: _removeAvatar,
          bio: _bioController.text.trim(),
          birthday: _selectedBirthday != null
              ? DateFormat('yyyy-MM-dd').format(_selectedBirthday!)
              : null,
          gender: _selectedGender,
          provinceId: _selectedProvince?.id,
          wardId: _selectedWard?.id,
        ),
      );

      if (!mounted) return;
      context.read<AuthBloc>().add(AuthProfileUpdatedEvent(updatedUser));
      AppNotification.showSuccess(context, t('profileUpdateSuccess'));
      context.pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        AppNotification.showError(context, e.message);
      }
    } catch (_) {
      if (mounted) {
        AppNotification.showError(context, t('errors.unexpected'));
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Widget _buildAvatarEditor(UserModel? user) {
    final imageProvider =
        _pickedAvatarFile != null ? FileImage(_pickedAvatarFile!) : null;
    final displayUrl = _removeAvatar ? null : _initialAvatarUrl;

    return Center(
      child: Column(
        children: [
          GestureDetector(
            onTap: _showAvatarOptions,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AppAvatar(
                  imageProvider: imageProvider,
                  imageUrl: imageProvider == null ? displayUrl : null,
                  initials: user?.initials,
                  fallbackIcon: Icons.person_outline_rounded,
                  color: DefaultColors.primary,
                  size: 88,
                  isCircle: true,
                ),
                if (_isUploadingAvatar)
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: DefaultColors.black.withValues(alpha: 0.45),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            DefaultColors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: DefaultColors.primary,
                      shape: BoxShape.circle,
                      border: Border.all(color: DefaultColors.white, width: 2),
                    ),
                    child: const Icon(
                      Icons.camera_alt_rounded,
                      size: 15,
                      color: DefaultColors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _isUploadingAvatar ? null : _showAvatarOptions,
            child: Text(
              t('profileChangeAvatar'),
              style: const TextStyle(
                fontSize: FontSizes.standard,
                fontWeight: FontWeight.w600,
                color: DefaultColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationFields() {
    GeneralBloc? generalBloc;
    try {
      generalBloc = context.read<GeneralBloc>();
    } on ProviderNotFoundException {
      generalBloc = null;
    }
    if (generalBloc == null) return const SizedBox.shrink();

    return BlocBuilder<GeneralBloc, GeneralState>(
      builder: (context, generalState) {
        final generalLoaded = generalState is GeneralLoaded
            ? generalState
            : const GeneralLoaded();

        final provinceOptions = <AppDropdownOption<int>>[
          ...generalLoaded.provinces.map(
            (p) => AppDropdownOption<int>(value: p.id, label: p.fullName),
          ),
          if (_selectedProvince != null &&
              !generalLoaded.provinces.any((p) => p.id == _selectedProvince!.id))
            AppDropdownOption<int>(
              value: _selectedProvince!.id,
              label: _selectedProvince!.fullName,
            ),
        ];

        final wardOptions = <AppDropdownOption<int>>[
          ...generalLoaded.wards.map(
            (w) => AppDropdownOption<int>(value: w.id, label: w.fullName),
          ),
          if (_selectedWard != null &&
              !generalLoaded.wards.any((w) => w.id == _selectedWard!.id))
            AppDropdownOption<int>(
              value: _selectedWard!.id,
              label: _selectedWard!.fullName,
            ),
        ];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppDropdownField<int>(
              value: _selectedProvince?.id,
              options: provinceOptions,
              isLoading: generalLoaded.isLoadingProvinces,
              onTap: () {
                if (generalLoaded.provinces.isEmpty) {
                  context.read<GeneralBloc>().add(
                    const GeneralProvincesLoadEvent(),
                  );
                }
              },
              labelText: t('fields.province'),
              hintText: t('fields.provinceHint'),
              searchHint: t('fields.searchHint'),
              emptyText: t('fields.noOptions'),
              prefixIcon: const Icon(
                Icons.location_city_outlined,
                color: DefaultColors.textSecondary,
              ),
              onChanged: (id) {
                final province = generalLoaded.provinces.firstWhere(
                  (p) => p.id == id,
                  orElse: () => _selectedProvince!,
                );
                setState(() {
                  _selectedProvince = province;
                  _selectedWard = null;
                });
                context.read<GeneralBloc>().add(GeneralWardsLoadEvent(id));
              },
            ),
            const SizedBox(height: 16),
            AppDropdownField<int>(
              value: _selectedWard?.id,
              options: wardOptions,
              enabled: _selectedProvince != null,
              isLoading: generalLoaded.isLoadingWards,
              onTap: () {
                if (_selectedProvince != null && generalLoaded.wards.isEmpty) {
                  context.read<GeneralBloc>().add(
                    GeneralWardsLoadEvent(_selectedProvince!.id),
                  );
                }
              },
              labelText: t('fields.ward'),
              hintText: t('fields.wardHint'),
              searchHint: t('fields.searchHint'),
              emptyText: t('fields.noOptions'),
              prefixIcon: const Icon(
                Icons.map_outlined,
                color: DefaultColors.textSecondary,
              ),
              onChanged: (id) {
                final ward = generalLoaded.wards.firstWhere(
                  (w) => w.id == id,
                  orElse: () => _selectedWard!,
                );
                setState(() => _selectedWard = ward);
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthBloc>().state;
    final user = authState is Authenticated ? authState.user : null;

    return LoadingOverlay(
      isLoading: _isSaving,
      child: Scaffold(
        backgroundColor: DefaultColors.white,
        appBar: AppBar(
          backgroundColor: DefaultColors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new,
              color: DefaultColors.primary,
              size: 20,
            ),
            onPressed: () => context.pop(),
          ),
          title: Text(
            t('profileEditTitle'),
            style: const TextStyle(
              color: DefaultColors.primary,
              fontSize: FontSizes.medium,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            child: Form(
              key: _formKey,
              autovalidateMode: _autovalidateMode,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildAvatarEditor(user),
                  const SizedBox(height: 16),

                  AppTextField(
                    controller: _emailController,
                    enabled: false,
                    labelText: t('fields.email'),
                    prefixIcon: const Icon(
                      Icons.email_outlined,
                      color: DefaultColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),

                  AppTextField(
                    controller: _fullNameController,
                    textInputAction: TextInputAction.next,
                    labelText: t('fields.fullName'),
                    hintText: t('fields.fullNameHint'),
                    prefixIcon: const Icon(
                      Icons.person_outline,
                      color: DefaultColors.textSecondary,
                    ),
                    validator: FieldRules.fullName(required: true),
                  ),
                  const SizedBox(height: 16),

                  AppTextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    labelText: t('fields.phoneNumber'),
                    hintText: t('fields.phoneNumberHint'),
                    prefixIcon: const Icon(
                      Icons.phone_outlined,
                      color: DefaultColors.textSecondary,
                    ),
                    validator: FieldRules.phone(required: false),
                  ),
                  const SizedBox(height: 16),

                  AppSegmentedSelect<Gender>(
                    labelText: t('fields.gender'),
                    selected: _selectedGender,
                    options: [
                      AppSelectOption(
                        value: Gender.male,
                        label: t('genderMale'),
                      ),
                      AppSelectOption(
                        value: Gender.female,
                        label: t('genderFemale'),
                      ),
                      AppSelectOption(
                        value: Gender.other,
                        label: t('genderOther'),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() => _selectedGender = value);
                    },
                  ),
                  const SizedBox(height: 16),

                  AppDatePickerField(
                    controller: _dobController,
                    selectedDate: _selectedBirthday,
                    firstDate: DateTime(1920),
                    lastDate: DateTime.now(),
                    initialDate:
                        _selectedBirthday ?? DateTime(DateTime.now().year - 22),
                    labelText: t('fields.dateOfBirth'),
                    hintText: t('fields.dateOfBirthHint'),
                    suffixIcon: _selectedBirthday != null
                        ? IconButton(
                            icon: const Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: DefaultColors.textSecondary,
                            ),
                            onPressed: () {
                              setState(() {
                                _selectedBirthday = null;
                                _dobController.clear();
                              });
                            },
                          )
                        : const Icon(
                            Icons.arrow_drop_down,
                            color: DefaultColors.textSecondary,
                          ),
                    onDateSelected: (date) {
                      setState(() => _selectedBirthday = date);
                    },
                  ),
                  const SizedBox(height: 16),

                  _buildLocationFields(),
                  const SizedBox(height: 16),

                  AppTextField(
                    controller: _bioController,
                    maxLines: 3,
                    textInputAction: TextInputAction.done,
                    labelText: t('fields.bio'),
                    hintText: t('fields.bioHint'),
                    validator: FieldRules.bio(),
                  ),
                  const SizedBox(height: 28),

                  AppButton(
                    text: t('common.saveChanges'),
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AvatarActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final bool isDanger;
  final VoidCallback onTap;

  const _AvatarActionTile({
    required this.icon,
    required this.title,
    this.isDanger = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isDanger ? DefaultColors.danger : DefaultColors.textPrimary;

    return Material(
      color: DefaultColors.background,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: FontSizes.standard,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
