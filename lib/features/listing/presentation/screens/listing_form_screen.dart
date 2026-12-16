import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/permission/permission_gate.dart';
import 'package:roomee/core/permission/permission_keys.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/screens/loading_screen.dart';
import 'package:roomee/core/validation/app_validators.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_banner.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_confirm_dialog.dart';
import 'package:roomee/core/widgets/app_date_picker_field.dart';
import 'package:roomee/core/widgets/app_dropdown_field.dart';
import 'package:roomee/core/widgets/app_icon_picker.dart';
import 'package:roomee/core/widgets/app_image_picker.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/core/widgets/app_segmented_select.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/general/data/general_repository.dart';
import 'package:roomee/features/listing/data/listing_repository.dart';
import 'package:roomee/features/listing/presentation/bloc/listing_bloc.dart';
import 'package:roomee/features/room/data/room_repository.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_model.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

class ListingFormScreen extends StatefulWidget {
  final String workspaceId;

  final String? listingId;
  final IListingRepository? listingRepository;
  final IRoomRepository? roomRepository;
  final IImageUploadRepository? imageUploadRepository;

  const ListingFormScreen({
    super.key,
    required this.workspaceId,
    this.listingId,
    this.listingRepository,
    this.roomRepository,
    this.imageUploadRepository,
  });

  @override
  State<ListingFormScreen> createState() => _ListingFormScreenState();
}

class _ListingFormScreenState extends State<ListingFormScreen> {
  late final IListingRepository _listingRepository =
      widget.listingRepository ?? ListingRepository();
  late final IImageUploadRepository _imageUploadRepository =
      widget.imageUploadRepository ?? GeneralRepository();

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _rentPriceController = TextEditingController();
  final TextEditingController _depositController = TextEditingController();
  final TextEditingController _minLeaseController = TextEditingController();

  DateTime? _availableFrom;
  ListingGenderPreference _gender = ListingGenderPreference.any;

  List<ImageModel> _images = const [];
  bool _isUploadingImages = false;

  int _imagePickerVersion = 0;

  List<ListingRoomOptionModel> _rooms = const [];
  String? _selectedRoomId;

  /// Null: chưa chọn phòng hoặc chưa tải xong → chỉ hiện ô chọn phòng.
  ListingRoomSourceModel? _source;
  ListingStatus _status = ListingStatus.draft;

  bool _isFetching = false;
  bool _roomsFailed = false;
  bool _sourceFailed = false;

  bool _isPublishing = false;
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  @override
  void initState() {
    super.initState();
    _isEditing ? _loadSource() : _loadRooms();
  }

  bool get _isEditing => widget.listingId != null;
  bool get _isDraft => _status == ListingStatus.draft;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _rentPriceController.dispose();
    _depositController.dispose();
    _minLeaseController.dispose();
    super.dispose();
  }

  Future<void> _loadRooms() async {
    setState(() {
      _isFetching = true;
      _roomsFailed = false;
    });
    try {
      final rooms = await _listingRepository.getRoomOptions(widget.workspaceId);
      if (!mounted) return;
      setState(() {
        _rooms = rooms;
        _isFetching = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _roomsFailed = true;
        _isFetching = false;
      });
    }
  }

  Future<void> _onRoomSelected(String roomId) async {
    if (roomId == _selectedRoomId) return;

    if (_source != null) {
      final confirmed = await AppConfirmDialog.show(
        context,
        title: t('listingChangeRoomTitle'),
        message: t('listingChangeRoomConfirm'),
        confirmText: t('listingChangeRoomAction'),
      );
      if (!mounted) return;
      if (confirmed != true) {
        setState(() {});
        return;
      }
    }

    _selectedRoomId = roomId;
    await _loadSource();
  }

  Future<ListingRoomSourceModel> _fetchSource() async {
    final listingId = widget.listingId;
    if (listingId == null) {
      return _listingRepository.getRoomSource(
        widget.workspaceId,
        _selectedRoomId!,
      );
    }

    final listing = await _listingRepository.getListingById(
      widget.workspaceId,
      listingId,
    );
    final room = listing.room;
    _status = listing.status;
    _selectedRoomId = room.id;
    _rooms = [
      ListingRoomOptionModel(
        id: room.id,
        code: room.code,
        name: room.name,
        floor: listing.detail!.room.floor,
      ),
    ];
    return ListingRoomSourceModel(room: room, detail: listing.detail!);
  }

  Future<void> _loadSource() async {
    setState(() {
      _source = null;
      _sourceFailed = false;
      _isFetching = true;
    });
    try {
      final source = await _fetchSource();
      if (!mounted) return;
      final detail = source.detail;
      _titleController.text = detail.title ?? '';
      _descriptionController.text = detail.description ?? '';
      _rentPriceController.text = FunctionHelper.formatNumber(detail.rentPrice);
      _depositController.text = FunctionHelper.formatNumber(detail.deposit);
      _minLeaseController.text = detail.minLeaseMonths?.toString() ?? '';
      setState(() {
        _source = source;
        _availableFrom = detail.availableFrom;
        _gender = detail.genderPreference;
        _resetImages(detail.images);
        _isPublishing = false;
        _autovalidateMode = AutovalidateMode.disabled;
        _isFetching = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sourceFailed = true;
        _isFetching = false;
      });
    }
  }

  void _resetImages(List<ImageModel> images) {
    _images = images;
    _isUploadingImages = false;
    _imagePickerVersion++;
  }

  Future<void> _editRoom() async {
    final roomId = _selectedRoomId!;
    setState(() => _isFetching = true);
    try {
      final room = await (widget.roomRepository ?? RoomRepository())
          .getRoomById(widget.workspaceId, roomId);
      if (!mounted) return;
      setState(() => _isFetching = false);

      final updated = await context.push<bool>(
        AppRoutes.editRoom,
        extra: {'workspaceId': widget.workspaceId, 'room': room},
      );
      if (updated != true || !mounted) return;

      setState(() => _isFetching = true);
      final source = await _fetchSource();
      final rooms = _isEditing
          ? _rooms
          : await _listingRepository.getRoomOptions(widget.workspaceId);
      if (!mounted) return;
      final currentPaths = source.detail.images.map((i) => i.path).toSet();
      final removedPaths = _source!.detail.images
          .map((i) => i.path)
          .where((path) => !currentPaths.contains(path))
          .toSet();
      setState(() {
        if (_images.any((i) => removedPaths.contains(i.path))) {
          _resetImages(
            _images.where((i) => !removedPaths.contains(i.path)).toList(),
          );
        }
        _rooms = rooms;
        _source = source;
        _isFetching = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isFetching = false);
      AppNotification.showError(
        context,
        e is ApiException ? e.message : t('listingLoadRoomSourceError'),
      );
    }
  }

  void _useRoomPrice() {
    setState(() {
      _rentPriceController.text = FunctionHelper.formatNumber(
        _source!.room.rentPrice,
      );
    });
  }

  bool _warnIfUploading() {
    if (_isUploadingImages) {
      AppNotification.showWarning(context, t('imagePickerWaitingUpload'));
    }
    return _isUploadingImages;
  }

  ListingDetailModel _currentDetail() {
    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    final detail = _source!.detail;

    return ListingDetailModel(
      title: title.isEmpty ? null : title,
      description: description.isEmpty ? null : description,
      rentPrice: FunctionHelper.parseGroupedInt(_rentPriceController.text) ?? 0,
      deposit: FunctionHelper.parseGroupedInt(_depositController.text) ?? 0,
      availableFrom: _availableFrom,
      minLeaseMonths: int.tryParse(_minLeaseController.text.trim()),
      genderPreference: _gender,
      images: _images,
      room: detail.room,
      serviceFees: detail.serviceFees,
      workspace: detail.workspace,
    );
  }

  void _openPreview() {
    if (_warnIfUploading()) return;

    context.push(
      AppRoutes.previewListing,
      extra: {'workspaceId': widget.workspaceId, 'detail': _currentDetail()},
    );
  }

  void _submit(ListingStatus status) {
    if (_warnIfUploading()) return;

    setState(() => _isPublishing = status == ListingStatus.published);
    final isFormValid = _formKey.currentState?.validate() ?? false;
    if (!isFormValid || (_isPublishing && _images.isEmpty)) {
      setState(() {
        _autovalidateMode = AutovalidateMode.onUserInteraction;
      });
      AppNotification.showWarning(context, t('listingFormInvalid'));
      return;
    }

    final detail = _currentDetail();
    final data = {
      if (!_isEditing) 'roomId': _selectedRoomId,
      'title': detail.title,
      'description': detail.description,
      'rentPrice': detail.rentPrice,
      'deposit': detail.deposit,
      'availableFrom': detail.availableFrom == null
          ? null
          : FunctionHelper.formatDate(
              detail.availableFrom,
              pattern: 'yyyy-MM-dd',
            ),
      'minLeaseMonths': detail.minLeaseMonths,
      'genderPreference': detail.genderPreference.value,
      'images': detail.images.map((image) => image.path).toList(),
      if (_isDraft) 'status': status.value,
    };
    context.read<ListingBloc>().add(
      _isEditing
          ? ListingUpdateEvent(
              workspaceId: widget.workspaceId,
              id: widget.listingId!,
              data: data,
            )
          : ListingCreateEvent(workspaceId: widget.workspaceId, data: data),
    );
  }

  void _onSaved(ListingStatus status) {
    final String messageKey;
    if (!_isDraft) {
      messageKey = 'listingUpdated';
    } else if (status == ListingStatus.published) {
      messageKey = 'listingPublished';
    } else {
      messageKey = 'listingDraftSaved';
    }
    AppNotification.showSuccess(context, t(messageKey));
    context.pop(true);
  }

  String? _validateAvailableFrom(String? value) {
    final status = _source!.room.status;
    final isRoomNotVacant =
        status == RoomStatus.occupied || status == RoomStatus.maintenance;
    if (!_isPublishing || !isRoomNotVacant) return null;

    final isPast =
        _availableFrom?.isBefore(DateUtils.dateOnly(DateTime.now())) ?? false;
    return isPast
        ? t('validateErrors.availableFromPast')
        : Validators.required()(value);
  }

  String _roomLabel(ListingRoomOptionModel room) {
    final name = room.name?.trim() ?? '';
    return [
      room.code,
      if (name.isNotEmpty && name != room.code) name,
      if (room.floor != null) t('roomFloorValue', {'floor': '${room.floor}'}),
    ].join(' - ');
  }

  AppDropdownOption<String> _buildRoomOption(ListingRoomOptionModel room) {
    final String? disabledReason;
    if (room.listingId != null) {
      disabledReason = t('listingRoomHasListing');
    } else if (room.status == RoomStatus.inactive) {
      disabledReason = t(room.status.labelKey);
    } else {
      disabledReason = null;
    }

    return AppDropdownOption<String>(
      value: room.id,
      label: _roomLabel(room),
      enabled: disabledReason == null,
      trailing: disabledReason == null
          ? null
          : AppBadge(text: disabledReason, color: DefaultColors.textSecondary),
    );
  }

  Widget _buildRoomPicker() {
    return AppDropdownField<String>(
      value: _selectedRoomId,
      enabled: !_isEditing,
      options: _rooms.map(_buildRoomOption).toList(),
      labelText: t('fields.listingRoom'),
      hintText: t('fields.listingRoomHint'),
      searchHint: t('fields.searchHint'),
      emptyText: t('listingNoRoom'),
      prefixIcon: const Icon(
        Icons.meeting_room_outlined,
        color: DefaultColors.textSecondary,
      ),
      onChanged: _onRoomSelected,
    );
  }

  Widget _buildRoomPriceDiff(ListingRoomModel room) {
    final price =
        FunctionHelper.parseGroupedInt(_rentPriceController.text) ?? 0;
    if (price == room.rentPrice) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            t('listingRoomPriceDiff', {
              'price': FunctionHelper.formatCurrency(room.rentPrice),
            }),
            style: const TextStyle(
              fontSize: FontSizes.small,
              color: DefaultColors.textSecondary,
            ),
          ),
          TextButton(
            onPressed: _useRoomPrice,
            child: Text(
              t('listingUseRoomPrice'),
              style: const TextStyle(
                fontSize: FontSizes.small,
                fontWeight: FontWeight.bold,
                color: DefaultColors.secondary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildImagePicker() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppImagePicker(
          key: ValueKey(_imagePickerVersion),
          isMultiple: true,
          maxImages: 10,
          allowSetCover: true,
          initialImages: _images,
          labelText: t('fields.listingImages'),
          helperText: t('fields.listingImagesHint', {'max': '10'}),
          customUploader: (files) => _imageUploadRepository.uploadImages(
            files,
            workspaceId: widget.workspaceId,
            scope: 'listing',
          ),
          onImagesChanged: (images) => setState(() => _images = images),
          onUploadingChanged: (isUploading) => _isUploadingImages = isUploading,
        ),
        if (_isPublishing && _images.isEmpty) ...[
          const SizedBox(height: 6),
          Text(
            t('validateErrors.listingImageRequired'),
            style: const TextStyle(
              fontSize: FontSizes.small,
              color: DefaultColors.danger,
            ),
          ),
        ],
      ],
    );
  }

  List<Widget> _buildEditableFields(ListingRoomSourceModel source) {
    final roomStatus = source.room.status;
    final isRoomNotVacant =
        roomStatus == RoomStatus.occupied ||
        roomStatus == RoomStatus.maintenance;

    return [
      _buildImagePicker(),
      const SizedBox(height: 20),
      AppTextField(
        controller: _titleController,
        textInputAction: TextInputAction.next,
        labelText: t('fields.listingTitle'),
        hintText: t('fields.listingTitleHint'),
        prefixIcon: const Icon(
          Icons.title_rounded,
          color: DefaultColors.textSecondary,
        ),
        validator: (value) =>
            FieldRules.listingTitle(required: _isPublishing)(value),
      ),
      const SizedBox(height: 20),
      AppTextField(
        controller: _descriptionController,
        maxLines: 5,
        keyboardType: TextInputType.multiline,
        labelText: t('fields.listingDescription'),
        hintText: t('fields.listingDescriptionHint'),
        helperText: t('listingPublicContentNote'),
        prefixIcon: const Icon(
          Icons.notes_outlined,
          color: DefaultColors.textSecondary,
        ),
        validator: (value) =>
            FieldRules.listingDescription(required: _isPublishing)(value),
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
              inputFormatters: const [ThousandsSeparatorInputFormatter()],
              prefixIcon: const Icon(
                Icons.payments_outlined,
                color: DefaultColors.textSecondary,
              ),
              validator: (value) =>
                  FieldRules.listingPrice(required: _isPublishing)(value),
              onChanged: (_) => setState(() {}),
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
              inputFormatters: const [ThousandsSeparatorInputFormatter()],
              prefixIcon: const Icon(
                Icons.savings_outlined,
                color: DefaultColors.textSecondary,
              ),
              validator: FieldRules.listingPrice(),
            ),
          ),
        ],
      ),
      _buildRoomPriceDiff(source.room),
      const SizedBox(height: 20),
      if (isRoomNotVacant) ...[
        AppBanner(
          type: AppBannerType.info,
          title: t('listingRoomNotVacant', {'status': t(roomStatus.labelKey)}),
        ),
        const SizedBox(height: 12),
      ],
      AppDatePickerField(
        selectedDate: _availableFrom,
        firstDate: DateUtils.dateOnly(DateTime.now()),
        labelText: t('fields.listingAvailableFrom'),
        hintText: t('fields.listingAvailableFromHint'),
        suffixIcon: _availableFrom == null
            ? const Icon(
                Icons.arrow_drop_down,
                color: DefaultColors.textSecondary,
              )
            : IconButton(
                tooltip: t('listingClearDate'),
                icon: const Icon(
                  Icons.close_rounded,
                  size: 20,
                  color: DefaultColors.textSecondary,
                ),
                onPressed: () => setState(() => _availableFrom = null),
              ),
        onDateSelected: (date) => setState(() => _availableFrom = date),
        validator: _validateAvailableFrom,
      ),
      const SizedBox(height: 20),
      AppTextField(
        controller: _minLeaseController,
        keyboardType: TextInputType.number,
        textInputAction: TextInputAction.done,
        labelText: t('fields.listingMinLease'),
        hintText: t('fields.listingMinLeaseHint'),
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        prefixIcon: const Icon(
          Icons.event_repeat_outlined,
          color: DefaultColors.textSecondary,
        ),
        validator: FieldRules.listingMinLeaseMonths(),
      ),
      const SizedBox(height: 20),
      AppSegmentedSelect<ListingGenderPreference>(
        selected: _gender,
        labelText: t('fields.listingGender'),
        options: ListingGenderPreference.values
            .map(
              (gender) =>
                  AppSelectOption(value: gender, label: t(gender.labelKey)),
            )
            .toList(),
        onChanged: (gender) => setState(() => _gender = gender),
      ),
    ];
  }

  Widget _buildReadOnlySection({
    required String title,
    required List<Widget> children,
    Widget? action,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DefaultColors.background,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DefaultColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 16,
                color: DefaultColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: FontSizes.standard,
                    fontWeight: FontWeight.bold,
                    color: DefaultColors.primary,
                  ),
                ),
              ),
              ?action,
            ],
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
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

  Widget _buildMutedText(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: FontSizes.small,
        color: DefaultColors.textHint,
      ),
    );
  }

  Widget _buildAmenityBadge(String text, IconData icon) {
    return AppBadge(
      text: text,
      icon: icon,
      textColor: DefaultColors.textPrimary,
      fontSize: FontSizes.small,
      borderRadius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    );
  }

  Widget _buildRoomSection(ListingDetailRoomModel room) {
    final languageCode = Localizations.localeOf(context).languageCode;
    final area = room.area ?? 0;

    return _buildReadOnlySection(
      title: t('listingRoomInfo'),
      action: PermissionGate(
        permission: Perm.roomEdit,
        child: IconButton(
          tooltip: t('listingEditRoomInfo'),
          visualDensity: VisualDensity.compact,
          icon: const Icon(
            Icons.edit_outlined,
            size: 20,
            color: DefaultColors.primary,
          ),
          onPressed: _editRoom,
        ),
      ),
      children: [
        _buildInfoRow(
          t('fields.roomArea'),
          area > 0
              ? t('roomAreaValue', {
                  'area': area.toStringAsFixed(area % 1 == 0 ? 0 : 1),
                })
              : '-',
        ),
        _buildInfoRow(
          t('fields.roomFloor'),
          room.floor != null
              ? t('roomFloorValue', {'floor': '${room.floor}'})
              : '-',
        ),
        _buildInfoRow(
          t('fields.maxOccupants'),
          t('roomOccupantsValue', {'count': '${room.maxOccupants}'}),
        ),
        const SizedBox(height: 8),
        if (room.amenities.isEmpty && room.customAmenities.isEmpty)
          _buildMutedText(t('roomAmenityEmpty'))
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final amenity in room.amenities)
                _buildAmenityBadge(
                  amenity.localizedName(languageCode),
                  AppIconCatalog.findByKey(amenity.icon) ??
                      Icons.check_circle_outline_rounded,
                ),
              for (final name in room.customAmenities)
                _buildAmenityBadge(name, Icons.add_circle_outline_rounded),
            ],
          ),
      ],
    );
  }

  Widget _buildServiceFeeSection(List<ListingServiceFeeModel> fees) {
    return _buildReadOnlySection(
      title: t('serviceFeeTitle'),
      children: [
        if (fees.isEmpty) _buildMutedText(t('listingNoServiceFee')),
        for (final fee in fees)
          _buildInfoRow(
            fee.name,
            ServiceFeeModel.formatPricePreview(
              chargeType: fee.chargeType,
              unit: fee.unit,
              price: fee.price,
            ),
          ),
        if (fees.any((fee) => fee.price <= 0)) ...[
          const SizedBox(height: 8),
          Text(
            t('listingFeeMissingPrice'),
            style: const TextStyle(
              fontSize: FontSizes.small,
              color: DefaultColors.warning,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildWorkspaceSection(ListingWorkspaceModel workspace) {
    final zalo = workspace.contactZalo?.trim() ?? '';

    return _buildReadOnlySection(
      title: t('listingPostedBy'),
      children: [
        Row(
          children: [
            AppAvatar(
              iconKey: workspace.icon,
              colorHex: workspace.color,
              fallbackIcon: workspace.type.defaultIcon,
              size: 42,
              iconSize: 22,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    workspace.name,
                    style: const TextStyle(
                      fontSize: FontSizes.standard,
                      fontWeight: FontWeight.bold,
                      color: DefaultColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    workspace.fullAddress,
                    style: const TextStyle(
                      fontSize: FontSizes.small,
                      color: DefaultColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _buildInfoRow(t('fields.contactName'), workspace.contactName),
        _buildInfoRow(t('fields.contactPhone'), workspace.contactPhone),
        if (zalo.isNotEmpty) _buildInfoRow('Zalo', zalo),
      ],
    );
  }

  Widget _buildBody() {
    final source = _source;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Form(
        key: _formKey,
        autovalidateMode: _autovalidateMode,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_roomsFailed)
              AppBanner(
                type: AppBannerType.danger,
                title: t('listingLoadRoomsError'),
                actionText: t('retry'),
                onAction: _loadRooms,
              )
            else if (!_isEditing || source != null)
              _buildRoomPicker(),
            if (_sourceFailed) ...[
              const SizedBox(height: 16),
              AppBanner(
                type: AppBannerType.danger,
                title: t(
                  _isEditing
                      ? 'listingLoadError'
                      : 'listingLoadRoomSourceError',
                ),
                actionText: t('retry'),
                onAction: _loadSource,
              ),
            ],
            if (!_isEditing && _selectedRoomId == null && !_roomsFailed) ...[
              const SizedBox(height: 12),
              _buildMutedText(t('listingPickRoomGuide')),
            ],
            if (source != null) ...[
              const SizedBox(height: 20),
              ..._buildEditableFields(source),
              const SizedBox(height: 24),
              _buildRoomSection(source.detail.room),
              const SizedBox(height: 16),
              _buildServiceFeeSection(source.detail.serviceFees),
              const SizedBox(height: 16),
              _buildWorkspaceSection(source.detail.workspace),
              const SizedBox(height: 24),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ListingBloc, ListingState>(
      listener: (context, state) {
        if (state is ListingCreateSuccess) {
          _onSaved(state.listing.status);
        } else if (state is ListingUpdateSuccess) {
          _onSaved(state.listing.status);
        } else if (state is ListingFailure) {
          AppNotification.showError(context, state.message);
        }
      },
      builder: (context, state) {
        return LoadingOverlay(
          isLoading: _isFetching || state is ListingLoading,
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
                t(_isEditing ? 'listingEditTitle' : 'listingCreateTitle'),
                style: const TextStyle(
                  color: DefaultColors.primary,
                  fontSize: FontSizes.medium,
                  fontWeight: FontWeight.bold,
                ),
              ),
              actions: [
                if (_source != null && _isDraft)
                  TextButton(
                    onPressed: () => _submit(ListingStatus.draft),
                    child: Text(
                      t('listingSaveDraft'),
                      style: const TextStyle(
                        fontSize: FontSizes.standard,
                        fontWeight: FontWeight.w600,
                        color: DefaultColors.secondary,
                      ),
                    ),
                  ),
              ],
            ),
            body: SafeArea(child: _buildBody()),
            bottomNavigationBar: _source == null
                ? null
                : SafeArea(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: AppButton(
                              text: t('listingPreview'),
                              type: AppButtonType.outline,
                              onPressed: _openPreview,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: AppButton(
                              text: t(
                                _isDraft ? 'listingPublish' : 'saveChanges',
                              ),
                              onPressed: () => _submit(
                                _isDraft ? ListingStatus.published : _status,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        );
      },
    );
  }
}
