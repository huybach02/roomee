import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_popup_menu.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

class RoomCard extends StatelessWidget {
  final RoomModel room;
  final VoidCallback onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDuplicate;
  final VoidCallback? onDelete;

  const RoomCard({
    super.key,
    required this.room,
    required this.onTap,
    this.onEdit,
    this.onDuplicate,
    this.onDelete,
  });

  Color _statusColor(RoomStatus status) {
    return switch (status) {
      RoomStatus.available => DefaultColors.success,
      RoomStatus.occupied => DefaultColors.primary,
      RoomStatus.maintenance => DefaultColors.warning,
      RoomStatus.inactive => DefaultColors.disabled,
    };
  }

  Widget _buildInfoItem(IconData icon, String text, {Color? color}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color ?? DefaultColors.textSecondary),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: FontSizes.small,
            fontWeight: FontWeight.w600,
            color: color ?? DefaultColors.textPrimary,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _statusColor(room.status);

    return Container(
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
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppAvatar(
                  imageUrl: room.primaryImageUrl,
                  fallbackIcon: Icons.meeting_room_outlined,
                  color: statusColor,
                  size: 52,
                  borderRadius: 14,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          AppBadge(
                            text: room.code,
                            color: DefaultColors.primary,
                            uppercase: true,
                          ),
                          AppBadge(
                            text: t(room.status.labelKey),
                            color: statusColor,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        room.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: FontSizes.standardUp,
                          fontWeight: FontWeight.bold,
                          color: DefaultColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          _buildInfoItem(
                            Icons.payments_outlined,
                            FunctionHelper.formatCurrency(room.rentPrice),
                            color: DefaultColors.secondary,
                          ),
                          if (room.floor != null)
                            _buildInfoItem(
                              Icons.stairs_outlined,
                              t('roomFloorValue', {
                                'floor': room.floor.toString(),
                              }),
                            ),
                          if (room.area != null && room.area! > 0)
                            _buildInfoItem(
                              Icons.square_foot_outlined,
                              t('roomAreaValue', {
                                'area': room.area! % 1 == 0
                                    ? room.area!.toStringAsFixed(0)
                                    : room.area!.toStringAsFixed(1),
                              }),
                            ),
                          if (room.maxOccupants > 0)
                            _buildInfoItem(
                              Icons.groups_outlined,
                              t('roomOccupantsValue', {
                                'count': room.maxOccupants.toString(),
                              }),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                AppPopupMenu<String>(
                  items: [
                    AppMenuItem(
                      value: 'detail',
                      title: t('actionViewDetail'),
                      icon: Icons.visibility_outlined,
                      iconColor: DefaultColors.primary,
                      onTap: onTap,
                    ),
                    if (onEdit != null)
                      AppMenuItem(
                        value: 'edit',
                        title: t('actionEdit'),
                        icon: Icons.edit_outlined,
                        iconColor: DefaultColors.secondary,
                        onTap: onEdit,
                      ),
                    if (onDuplicate != null)
                      AppMenuItem(
                        value: 'duplicate',
                        title: t('actionDuplicate'),
                        icon: Icons.copy_all_outlined,
                        iconColor: DefaultColors.primary,
                        onTap: onDuplicate,
                      ),
                    if (onDelete != null)
                      AppMenuItem(
                        value: 'delete',
                        title: t('actionDelete'),
                        icon: Icons.delete_outline_rounded,
                        isDanger: true,
                        onTap: onDelete,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
