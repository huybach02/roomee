import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/utils/function_helper.dart';

class NotificationTile extends StatelessWidget {
  final NotificationModel notification;
  final VoidCallback onTap;

  const NotificationTile({
    super.key,
    required this.notification,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final workspace = notification.workspace;
    final isUnread = !notification.isRead;

    return Material(
      color: isUnread
          ? DefaultColors.primary.withValues(alpha: 0.05)
          : DefaultColors.white,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppAvatar(
                iconKey: workspace?.icon,
                colorHex: workspace?.color,
                fallbackIcon: workspace == null
                    ? Icons.notifications_none_rounded
                    : Icons.apartment_rounded,
                size: 40,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notification.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: FontSizes.standard,
                        fontWeight: isUnread
                            ? FontWeight.bold
                            : FontWeight.w500,
                        color: DefaultColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      notification.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: FontSizes.small,
                        color: DefaultColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        if (workspace != null) ...[
                          Flexible(child: _buildWorkspaceInfo(workspace)),
                          const SizedBox(width: 8),
                        ],
                        Text(
                          FunctionHelper.formatDateTime(
                            notification.createdAt?.toLocal(),
                          ),
                          style: const TextStyle(
                            fontSize: FontSizes.small,
                            color: DefaultColors.textHint,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (isUnread)
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(left: 8, top: 6),
                  decoration: const BoxDecoration(
                    color: DefaultColors.secondary,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWorkspaceInfo(NotificationWorkspaceModel workspace) {
    final name = workspace.isDeleted
        ? '${workspace.name} (${t('notificationWorkspaceDeleted')})'
        : workspace.name;

    return Opacity(
      opacity: workspace.isDeleted ? 0.5 : 1,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (workspace.code.isNotEmpty) ...[
            AppBadge(
              text: workspace.code,
              colorHex: workspace.color,
              uppercase: true,
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: FontSizes.small,
                fontWeight: FontWeight.w600,
                color: DefaultColors.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
