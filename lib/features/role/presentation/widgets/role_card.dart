import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_popup_menu.dart';
import 'package:roomee/features/role/data/models/role_model.dart';

class RoleCard extends StatelessWidget {
  final RoleModel role;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const RoleCard({
    super.key,
    required this.role,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final description = role.description?.trim() ?? '';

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
                const AppAvatar(
                  icon: Icons.admin_panel_settings_outlined,
                  color: DefaultColors.primary,
                  size: 48,
                  borderRadius: 14,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        role.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: FontSizes.standardUp,
                          fontWeight: FontWeight.bold,
                          color: DefaultColors.textPrimary,
                        ),
                      ),
                      if (description.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          description,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: FontSizes.small,
                            color: DefaultColors.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      AppBadge(
                        text: t('roleGrantedCount', {
                          'count': '${role.grantedCount}',
                        }),
                        color: DefaultColors.secondary,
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
                    AppMenuItem(
                      value: 'edit',
                      title: t('actionEdit'),
                      icon: Icons.edit_outlined,
                      iconColor: DefaultColors.secondary,
                      onTap: onEdit,
                    ),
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
