import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_bottom_sheet.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/features/room/data/room_repository.dart';

class AmenityCopySheet extends StatefulWidget {
  final String workspaceId;
  final String? excludeRoomId;
  final IRoomRepository? repository;

  const AmenityCopySheet({
    super.key,
    required this.workspaceId,
    this.excludeRoomId,
    this.repository,
  });

  /// Mở sheet chọn phòng nguồn để sao chép tiện nghi.
  /// Trả về chi tiết phòng được chọn (null nếu người dùng đóng sheet).
  static Future<RoomModel?> open(
    BuildContext context, {
    required String workspaceId,
    String? excludeRoomId,
    IRoomRepository? repository,
  }) {
    return AppBottomSheet.show<RoomModel>(
      context,
      title: t('roomAmenityCopyTitle'),
      subtitle: t('roomAmenityCopySubtitle'),
      heightFactor: 0.7,
      builder: (_) => AmenityCopySheet(
        workspaceId: workspaceId,
        excludeRoomId: excludeRoomId,
        repository: repository,
      ),
    );
  }

  @override
  State<AmenityCopySheet> createState() => _AmenityCopySheetState();
}

class _AmenityCopySheetState extends State<AmenityCopySheet> {
  late final IRoomRepository _roomRepository =
      widget.repository ?? RoomRepository();

  List<RoomAmenitySourceModel> _rooms = const [];
  bool _isLoading = true;
  bool _hasError = false;
  String? _loadingRoomId;

  @override
  void initState() {
    super.initState();
    _loadRooms();
  }

  Future<void> _loadRooms() async {
    setState(() {
      _isLoading = true;
      _hasError = false;
    });

    try {
      final rooms = await _roomRepository.getAmenitySourceRooms(
        widget.workspaceId,
      );
      if (!mounted) return;
      setState(() {
        _rooms = rooms
            .where((room) => room.id != widget.excludeRoomId)
            .toList();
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

  Future<void> _selectRoom(RoomAmenitySourceModel room) async {
    if (_loadingRoomId != null) return;
    setState(() => _loadingRoomId = room.id);

    try {
      final detail = await _roomRepository.getRoomById(
        widget.workspaceId,
        room.id,
      );
      if (!mounted) return;
      Navigator.of(context).pop(detail);
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadingRoomId = null);
      AppNotification.showError(context, error.toString());
    }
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
          onPressed: _loadRooms,
        ),
      );
    }

    if (_rooms.isEmpty) {
      return AppEmptyState(
        title: t('roomAmenityCopyEmpty'),
        icon: Icons.meeting_room_outlined,
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      itemCount: _rooms.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) => _buildRoomTile(_rooms[index]),
    );
  }

  Widget _buildRoomTile(RoomAmenitySourceModel room) {
    final isLoading = _loadingRoomId == room.id;

    return Material(
      color: DefaultColors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _selectRoom(room),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: DefaultColors.border),
          ),
          child: Row(
            children: [
              AppAvatar(
                imageUrl: room.primaryImageUrl,
                fallbackIcon: Icons.meeting_room_outlined,
                color: DefaultColors.primary,
                size: 48,
                borderRadius: 12,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      room.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: FontSizes.standard,
                        fontWeight: FontWeight.w600,
                        color: DefaultColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (room.code.isNotEmpty)
                          AppBadge(
                            text: room.code,
                            color: DefaultColors.primary,
                            fontSize: FontSizes.small,
                            uppercase: true,
                          ),
                        Text(
                          t('roomAmenityCount', {
                            'count': '${room.amenityCount}',
                          }),
                          style: const TextStyle(
                            fontSize: FontSizes.small,
                            color: DefaultColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (isLoading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                const Icon(
                  Icons.chevron_right_rounded,
                  color: DefaultColors.textSecondary,
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return _buildContent();
  }
}
