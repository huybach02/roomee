import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/permission/permission_gate.dart';
import 'package:roomee/core/permission/permission_keys.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/screens/loading_screen.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_confirm_dialog.dart';
import 'package:roomee/core/widgets/app_icon_picker.dart';
import 'package:roomee/core/widgets/app_image_picker.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/features/room/data/room_repository.dart';
import 'package:roomee/features/room/presentation/bloc/room_bloc.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

class DetailRoomScreen extends StatefulWidget {
  final String workspaceId;
  final RoomModel room;
  final IRoomRepository? roomRepository;

  const DetailRoomScreen({
    super.key,
    required this.workspaceId,
    required this.room,
    this.roomRepository,
  });

  @override
  State<DetailRoomScreen> createState() => _DetailRoomScreenState();
}

class _DetailRoomScreenState extends State<DetailRoomScreen> {
  late final IRoomRepository _roomRepository =
      widget.roomRepository ?? RoomRepository();

  late RoomModel _room;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _room = widget.room;
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    try {
      final room = await _roomRepository.getRoomById(
        widget.workspaceId,
        widget.room.id,
      );
      if (!mounted) return;
      setState(() => _room = room);
    } catch (_) {}
  }

  Widget _buildAmenitySection() {
    final languageCode = Localizations.localeOf(context).languageCode;
    final hasAmenities =
        _room.amenities.isNotEmpty || _room.customAmenities.isNotEmpty;

    return _buildSection(
      title: t('roomAmenitiesTitle'),
      children: [
        if (!hasAmenities)
          Text(
            t('roomAmenityEmpty'),
            style: const TextStyle(
              fontSize: FontSizes.standard,
              color: DefaultColors.textHint,
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final amenity in _room.amenities)
                AppBadge(
                  text: amenity.localizedName(languageCode),
                  icon:
                      AppIconCatalog.findByKey(amenity.icon) ??
                      Icons.check_circle_outline_rounded,
                  textColor: DefaultColors.textPrimary,
                  fontSize: FontSizes.small,
                  borderRadius: 20,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                ),
              for (final name in _room.customAmenities)
                AppBadge(
                  text: name,
                  icon: Icons.add_circle_outline_rounded,
                  color: DefaultColors.secondary,
                  textColor: DefaultColors.textPrimary,
                  fontSize: FontSizes.small,
                  borderRadius: 20,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                ),
            ],
          ),
      ],
    );
  }

  Color _statusColor(RoomStatus status) {
    return switch (status) {
      RoomStatus.available => DefaultColors.success,
      RoomStatus.occupied => DefaultColors.primary,
      RoomStatus.maintenance => DefaultColors.warning,
      RoomStatus.inactive => DefaultColors.disabled,
    };
  }

  Future<void> _navigateToEdit() async {
    final updated = await context.push<bool>(
      AppRoutes.editRoom,
      extra: {'workspaceId': widget.workspaceId, 'room': _room},
    );
    if (updated == true && mounted) {
      context.pop(true);
    }
  }

  void _confirmDelete() {
    AppConfirmDialog.show(
      context,
      title: t('deleteConfirmTitle'),
      message: t('roomDeleteConfirm', {'name': _room.displayName}),
      confirmText: t('actionDelete'),
      isDanger: true,
      onConfirm: () {
        context.read<RoomBloc>().add(
          RoomDeleteEvent(workspaceId: widget.workspaceId, id: _room.id),
        );
      },
    );
  }

  Widget _buildSection({
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: DefaultColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DefaultColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: FontSizes.standard,
              fontWeight: FontWeight.bold,
              color: DefaultColors.primary,
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: DefaultColors.border),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: DefaultColors.textSecondary),
            const SizedBox(width: 8),
          ],
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: FontSizes.standard,
                color: DefaultColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isNotEmpty ? value : '-',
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

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor(_room.status);

    return BlocConsumer<RoomBloc, RoomState>(
      listener: (context, state) {
        if (state is RoomLoaded && state.workspaceId == widget.workspaceId) {
          final fresh = state.rooms
              .where((item) => item.id == _room.id)
              .firstOrNull;
          if (fresh != null) {
            // Bản ghi trong danh sách không có tiện nghi: giữ tiện nghi đã tải từ chi tiết.
            _room = fresh.copyWith(
              amenities: fresh.amenities.isEmpty
                  ? _room.amenities
                  : fresh.amenities,
              customAmenities: fresh.customAmenities.isEmpty
                  ? _room.customAmenities
                  : fresh.customAmenities,
            );
          }
        }

        setState(() {
          _isLoading = state is RoomLoading;
        });

        if (state is RoomDeleteSuccess &&
            state.workspaceId == widget.workspaceId &&
            state.id == _room.id) {
          AppNotification.showSuccess(context, t('roomDeleteSuccess'));
          context.pop(true);
        } else if (state is RoomFailure) {
          AppNotification.showError(context, state.message);
        }
      },
      builder: (context, state) {
        return LoadingOverlay(
          isLoading: _isLoading,
          child: Scaffold(
            backgroundColor: DefaultColors.background,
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
                t('detailRoomTitle'),
                style: const TextStyle(
                  color: DefaultColors.primary,
                  fontSize: FontSizes.medium,
                  fontWeight: FontWeight.bold,
                ),
              ),
              actions: [
                PermissionGate(
                  permission: Perm.roomEdit,
                  child: IconButton(
                    icon: const Icon(
                      Icons.edit_outlined,
                      color: DefaultColors.primary,
                    ),
                    tooltip: t('actionEdit'),
                    onPressed: _navigateToEdit,
                  ),
                ),
                PermissionGate(
                  permission: Perm.roomDelete,
                  child: IconButton(
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: DefaultColors.danger,
                    ),
                    tooltip: t('actionDelete'),
                    onPressed: _confirmDelete,
                  ),
                ),
              ],
            ),
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16.0,
                  vertical: 16.0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20.0),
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
                      child: Row(
                        children: [
                          AppAvatar(
                            imageUrl: _room.primaryImageUrl,
                            fallbackIcon: Icons.meeting_room_outlined,
                            color: statusColor,
                            size: 64,
                            borderRadius: 16,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _room.displayName,
                                  style: const TextStyle(
                                    fontSize: FontSizes.large,
                                    fontWeight: FontWeight.bold,
                                    color: DefaultColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    if (_room.code.isNotEmpty)
                                      AppBadge(
                                        text: _room.code,
                                        color: DefaultColors.primary,
                                        fontSize: FontSizes.small,
                                        uppercase: true,
                                      ),
                                    AppBadge(
                                      text: t(_room.status.labelKey),
                                      color: statusColor,
                                      fontSize: FontSizes.small,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    if (_room.images.isNotEmpty) ...[
                      _buildSection(
                        title: t('fields.roomImages'),
                        children: [
                          SizedBox(
                            height: 104,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: _room.images.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 10),
                              itemBuilder: (context, index) {
                                final image = _room.images[index];
                                return GestureDetector(
                                  onTap: () => AppImagePicker.showImagePreview(
                                    context,
                                    imageUrl: image.url,
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Container(
                                      width: 104,
                                      height: 104,
                                      decoration: BoxDecoration(
                                        color: DefaultColors.background,
                                        border: Border.all(
                                          color: DefaultColors.border,
                                        ),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Image.network(
                                        image.url,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) => const Icon(
                                          Icons.broken_image_outlined,
                                          color: DefaultColors.textHint,
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],

                    _buildAmenitySection(),
                    const SizedBox(height: 16),

                    _buildSection(
                      title: t('basicInfo'),
                      children: [
                        _buildInfoRow(
                          t('fields.roomCode'),
                          _room.code,
                          icon: Icons.tag_rounded,
                        ),
                        _buildInfoRow(
                          t('fields.roomName'),
                          _room.name ?? '',
                          icon: Icons.meeting_room_outlined,
                        ),
                        _buildInfoRow(
                          t('fields.roomFloor'),
                          _room.floor != null
                              ? t('roomFloorValue', {
                                  'floor': _room.floor.toString(),
                                })
                              : '-',
                          icon: Icons.stairs_outlined,
                        ),
                        _buildInfoRow(
                          t('fields.roomArea'),
                          _room.area != null && _room.area! > 0
                              ? t('roomAreaValue', {
                                  'area': _room.area! % 1 == 0
                                      ? _room.area!.toStringAsFixed(0)
                                      : _room.area!.toStringAsFixed(1),
                                })
                              : '-',
                          icon: Icons.square_foot_outlined,
                        ),
                        _buildInfoRow(
                          t('fields.maxOccupants'),
                          t('roomOccupantsValue', {
                            'count': _room.maxOccupants.toString(),
                          }),
                          icon: Icons.groups_outlined,
                        ),
                        _buildInfoRow(
                          t('fields.rentPrice'),
                          FunctionHelper.formatCurrency(_room.rentPrice),
                          icon: Icons.payments_outlined,
                        ),
                        _buildInfoRow(
                          t('fields.deposit'),
                          FunctionHelper.formatCurrency(_room.deposit),
                          icon: Icons.savings_outlined,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    if (_room.description != null &&
                        _room.description!.isNotEmpty) ...[
                      _buildSection(
                        title: t('fields.roomDescription'),
                        children: [
                          Text(
                            _room.description!,
                            style: const TextStyle(
                              fontSize: FontSizes.standard,
                              height: 1.5,
                              color: DefaultColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],

                    _buildSection(
                      title: t('systemInfo'),
                      children: [
                        _buildInfoRow(
                          t('fields.status'),
                          t(_room.status.labelKey),
                          icon: Icons.info_outline_rounded,
                        ),
                        _buildInfoRow(
                          t('createdAtLabel'),
                          FunctionHelper.formatDateTime(_room.createdAt),
                          icon: Icons.calendar_today_outlined,
                        ),
                        _buildInfoRow(
                          t('updatedAtLabel'),
                          FunctionHelper.formatDateTime(_room.updatedAt),
                          icon: Icons.history_outlined,
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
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
