import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_popup_menu.dart';
import 'package:roomee/utils/constanst.dart';

class StaffCard extends StatelessWidget {
  final StaffModel staff;
  final VoidCallback onTap;
  /// `null` = ẩn thao tác tương ứng (không có quyền).
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const StaffCard({
    super.key,
    required this.staff,
    required this.onTap,
    this.onEdit,
    this.onDelete,
  });

  Widget _buildInfoItem(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: DefaultColors.textSecondary),
        const SizedBox(width: 4),
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: FontSizes.small,
              fontWeight: FontWeight.w600,
              color: DefaultColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  Color _employeeStatusColor(StaffEmploymentStatus status) {
    return switch (status) {
      StaffEmploymentStatus.probation => DefaultColors.warning,
      StaffEmploymentStatus.active => DefaultColors.success,
      StaffEmploymentStatus.onLeave => DefaultColors.disabled,
    };
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = _employeeStatusColor(staff.employeeStatus);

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
                  imageUrl: staff.avatarUrl,
                  initials: staff.initials,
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
                          if (staff.staffCode.isNotEmpty)
                            AppBadge(
                              text: staff.staffCode,
                              color: DefaultColors.primary,
                            ),
                          AppBadge(
                            text: t(staff.employeeStatusLabelKey),
                            color: statusColor,
                          ),
                          if (!staff.isActive)
                            AppBadge(
                              text: t('staffAccountLocked'),
                              color: DefaultColors.danger,
                            ),
                          if (!staff.isEmailVerified)
                            AppBadge(
                              text: t('staffPendingPassword'),
                              color: DefaultColors.warning,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        staff.displayName,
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
                          _buildInfoItem(Icons.email_outlined, staff.email),
                          if (staff.phoneNumber != null &&
                              staff.phoneNumber!.isNotEmpty)
                            _buildInfoItem(
                              Icons.phone_outlined,
                              staff.phoneNumber!,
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
