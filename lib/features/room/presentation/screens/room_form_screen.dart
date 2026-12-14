import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/screens/loading_screen.dart';
import 'package:roomee/core/validation/app_validators.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_dropdown_field.dart';
import 'package:roomee/core/widgets/app_image_picker.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/amenity/presentation/widgets/room_amenity_section.dart';
import 'package:roomee/features/room/data/room_repository.dart';
import 'package:roomee/features/room/presentation/bloc/room_bloc.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

class RoomFormScreen extends StatefulWidget {
  final String workspaceId;
  final RoomModel? room;
  final IRoomRepository? roomRepository;

  const RoomFormScreen({
    super.key,
    required this.workspaceId,
    this.room,
    this.roomRepository,
  });

  bool get isEditMode => room != null;

  @override
  State<RoomFormScreen> createState() => _RoomFormScreenState();
}

class _RoomFormScreenState extends State<RoomFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _codeController;
  late final TextEditingController _nameController;
  late final TextEditingController _floorController;
  late final TextEditingController _areaController;
  late final TextEditingController _rentPriceController;
  late final TextEditingController _depositController;
  late final TextEditingController _maxOccupantsController;
  late final TextEditingController _descriptionController;

  late RoomStatus _selectedStatus;
  late List<String> _imagePaths;
  late List<AmenityModel> _amenities;
  late List<String> _customAmenities;

  bool _amenitiesLoaded = true;
  bool _isFetchingDetail = false;
  bool _isUploadingImages = false;
  bool _isLoading = false;
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  @override
  void initState() {
    super.initState();
    final room = widget.room;

    _codeController = TextEditingController(text: room?.code ?? '');
    _nameController = TextEditingController(text: room?.name ?? '');
    _floorController = TextEditingController(
      text: room?.floor?.toString() ?? '',
    );
    _areaController = TextEditingController(text: room?.area?.toString() ?? '');
    _rentPriceController = TextEditingController(
      text: room != null ? FunctionHelper.formatNumber(room.rentPrice) : '',
    );
    _depositController = TextEditingController(
      text: room != null ? FunctionHelper.formatNumber(room.deposit) : '',
    );
    _maxOccupantsController = TextEditingController(
      text: (room?.maxOccupants ?? 1).toString(),
    );
    _descriptionController = TextEditingController(
      text: room?.description ?? '',
    );
    _selectedStatus = room?.status ?? RoomStatus.available;
    _imagePaths = room?.images.map((img) => img.path).toList() ?? [];
    _amenities = [...?room?.amenities];
    _customAmenities = [...?room?.customAmenities];

    if (widget.isEditMode) {
      _amenitiesLoaded = false;
      _loadRoomDetail();
    }
  }

  Future<void> _loadRoomDetail() async {
    setState(() => _isFetchingDetail = true);

    try {
      final room = await (widget.roomRepository ?? RoomRepository())
          .getRoomById(
        widget.workspaceId,
        widget.room!.id,
      );
      if (!mounted) return;
      setState(() {
        _amenities = room.amenities;
        _customAmenities = room.customAmenities;
        _amenitiesLoaded = true;
        _isFetchingDetail = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isFetchingDetail = false);
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _floorController.dispose();
    _areaController.dispose();
    _rentPriceController.dispose();
    _depositController.dispose();
    _maxOccupantsController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _submitForm() {
    if (_isFetchingDetail) return;

    if (_isUploadingImages) {
      AppNotification.showWarning(context, t('imagePickerWaitingUpload'));
      return;
    }

    if (!(_formKey.currentState?.validate() ?? false)) {
      setState(() {
        _autovalidateMode = AutovalidateMode.onUserInteraction;
      });
      return;
    }

    final name = _nameController.text.trim();
    final description = _descriptionController.text.trim();
    final floor = int.tryParse(_floorController.text.trim());
    final area = double.tryParse(
      _areaController.text.trim().replaceAll(',', '.'),
    );
    final rentPrice =
        FunctionHelper.parseGroupedInt(_rentPriceController.text) ?? 0;
    final deposit =
        FunctionHelper.parseGroupedInt(_depositController.text) ?? 0;
    final maxOccupants = int.tryParse(_maxOccupantsController.text.trim()) ?? 1;

    final data = <String, dynamic>{
      'code': _codeController.text.trim().toUpperCase(),
      'name': name.isEmpty ? null : name,
      'floor': floor,
      'area': area,
      'rentPrice': rentPrice,
      'deposit': deposit,
      'maxOccupants': maxOccupants,
      'status': _selectedStatus.value,
      'description': description.isEmpty ? null : description,
      if (_amenitiesLoaded) ...{
        'amenityIds': _amenities.map((amenity) => amenity.id).toList(),
        'customAmenities': _customAmenities,
      },
      if (_imagePaths.isNotEmpty || widget.isEditMode) 'images': _imagePaths,
    };

    if (widget.isEditMode) {
      context.read<RoomBloc>().add(
        RoomUpdateEvent(
          workspaceId: widget.workspaceId,
          id: widget.room!.id,
          data: data,
        ),
      );
    } else {
      context.read<RoomBloc>().add(
        RoomCreateEvent(workspaceId: widget.workspaceId, data: data),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isEditMode ? t('roomEditTitle') : t('roomCreateTitle');
    final subtitle = widget.isEditMode
        ? t('roomEditSubtitle')
        : t('roomCreateSubtitle');
    final buttonText = widget.isEditMode
        ? t('common.saveChanges')
        : t('common.createButton');

    return BlocConsumer<RoomBloc, RoomState>(
      listener: (context, state) {
        setState(() {
          _isLoading = state is RoomLoading;
        });

        if (state is RoomCreateSuccess &&
            state.workspaceId == widget.workspaceId) {
          AppNotification.showSuccess(context, t('roomCreateSuccess'));
          context.pop(true);
        } else if (state is RoomUpdateSuccess &&
            state.workspaceId == widget.workspaceId) {
          AppNotification.showSuccess(context, t('roomUpdateSuccess'));
          context.pop(true);
        } else if (state is RoomFailure) {
          AppNotification.showError(context, state.message);
        }
      },
      builder: (context, state) {
        return LoadingOverlay(
          isLoading: _isLoading || _isFetchingDetail,
          child: Scaffold(
            backgroundColor: DefaultColors.white,
            appBar: AppBar(
              backgroundColor: DefaultColors.white,
              elevation: 0,
              leading: IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_new,
                  color: DefaultColors.primary,
                ),
                onPressed: () => context.pop(),
              ),
              title: Text(
                title,
                style: const TextStyle(
                  color: DefaultColors.primary,
                  fontSize: FontSizes.medium,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24.0,
                  vertical: 16.0,
                ),
                child: Form(
                  key: _formKey,
                  autovalidateMode: _autovalidateMode,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: FontSizes.standard,
                          color: DefaultColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 24),

                      AppTextField(
                        controller: _codeController,
                        textInputAction: TextInputAction.next,
                        labelText: t('fields.roomCode'),
                        hintText: t('fields.roomCodeHint'),
                        inputFormatters: const [
                          RoomCodeFormatter(
                            maxLength: ValidationConfig.roomCodeMax,
                          ),
                        ],
                        prefixIcon: const Icon(
                          Icons.tag_rounded,
                          color: DefaultColors.textSecondary,
                        ),
                        validator: FieldRules.roomCode(required: true),
                      ),
                      const SizedBox(height: 20),

                      AppTextField(
                        controller: _nameController,
                        textInputAction: TextInputAction.next,
                        labelText: t('fields.roomName'),
                        hintText: t('fields.roomNameHint'),
                        prefixIcon: const Icon(
                          Icons.meeting_room_outlined,
                          color: DefaultColors.textSecondary,
                        ),
                        validator: Validators.maxLength(100),
                      ),
                      const SizedBox(height: 20),

                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: AppTextField(
                              controller: _floorController,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.next,
                              labelText: t('fields.roomFloor'),
                              hintText: t('fields.roomFloorHint'),
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              prefixIcon: const Icon(
                                Icons.stairs_outlined,
                                color: DefaultColors.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: AppTextField(
                              controller: _areaController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              textInputAction: TextInputAction.next,
                              labelText: t('fields.roomArea'),
                              hintText: t('fields.roomAreaHint'),
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'[0-9.,]'),
                                ),
                              ],
                              prefixIcon: const Icon(
                                Icons.square_foot_outlined,
                                color: DefaultColors.textSecondary,
                              ),
                              validator: Validators.pattern(
                                RegExp(r'^\d+([.,]\d+)?$'),
                                'validateErrors.invalidNumber',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: AppTextField(
                              controller: _rentPriceController,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.next,
                              labelText: t('fields.rentPrice'),
                              hintText: t('fields.rentPriceHint'),
                              inputFormatters: const [
                                ThousandsSeparatorInputFormatter(),
                              ],
                              prefixIcon: const Icon(
                                Icons.payments_outlined,
                                color: DefaultColors.textSecondary,
                              ),
                              validator: Validators.required(),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: AppTextField(
                              controller: _depositController,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.next,
                              labelText: t('fields.deposit'),
                              hintText: t('fields.depositHint'),
                              inputFormatters: const [
                                ThousandsSeparatorInputFormatter(),
                              ],
                              prefixIcon: const Icon(
                                Icons.savings_outlined,
                                color: DefaultColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      AppTextField(
                        controller: _maxOccupantsController,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                        labelText: t('fields.maxOccupants'),
                        hintText: t('fields.maxOccupantsHint'),
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        prefixIcon: const Icon(
                          Icons.groups_outlined,
                          color: DefaultColors.textSecondary,
                        ),
                        validator: Validators.required(),
                      ),
                      const SizedBox(height: 20),

                      AppDropdownField<RoomStatus>(
                        value: _selectedStatus,
                        options: RoomStatus.values
                            .map(
                              (status) => AppDropdownOption<RoomStatus>(
                                value: status,
                                label: t(status.labelKey),
                              ),
                            )
                            .toList(),
                        labelText: t('fields.status'),
                        hintText: t('fields.status'),
                        prefixIcon: const Icon(
                          Icons.info_outline_rounded,
                          color: DefaultColors.textSecondary,
                        ),
                        onChanged: (status) {
                          setState(() {
                            _selectedStatus = status;
                          });
                        },
                      ),
                      const SizedBox(height: 20),

                      AppTextField(
                        controller: _descriptionController,
                        maxLines: 3,
                        textInputAction: TextInputAction.next,
                        labelText: t('fields.roomDescription'),
                        hintText: t('fields.roomDescriptionHint'),
                        prefixIcon: const Icon(
                          Icons.notes_outlined,
                          color: DefaultColors.textSecondary,
                        ),
                        validator: Validators.maxLength(500),
                      ),
                      const SizedBox(height: 20),

                      RoomAmenitySection(
                        workspaceId: widget.workspaceId,
                        roomId: widget.room?.id,
                        amenities: _amenities,
                        customAmenities: _customAmenities,
                        onAmenitiesChanged: (amenities) {
                          setState(() {
                            _amenities = amenities;
                          });
                        },
                        onCustomAmenitiesChanged: (customAmenities) {
                          setState(() {
                            _customAmenities = customAmenities;
                          });
                        },
                      ),
                      const SizedBox(height: 20),

                      AppImagePicker(
                        isMultiple: true,
                        maxImages: 10,
                        workspaceId: widget.workspaceId,
                        initialImages: widget.room?.images ?? const [],
                        labelText: t('fields.roomImages'),
                        helperText: t('fields.roomImagesHint', {'max': '10'}),
                        onChanged: (paths) {
                          _imagePaths = paths;
                        },
                        onUploadingChanged: (isUploading) {
                          if (_isUploadingImages != isUploading) {
                            setState(() {
                              _isUploadingImages = isUploading;
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 32),

                      AppButton(
                        text: buttonText,
                        type: AppButtonType.primary,
                        onPressed: _submitForm,
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
