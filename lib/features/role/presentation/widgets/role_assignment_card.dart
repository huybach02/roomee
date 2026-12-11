import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/features/role/data/models/permission_catalog_model.dart';
import 'package:roomee/features/role/data/models/role_assignment_model.dart';
import 'package:roomee/features/role/presentation/widgets/permission_matrix.dart';

/// Card 1 phân công vai trò: thu gọn = tóm tắt, mở rộng = bảng quyền chỉ xem
/// + nút thao tác (chỉ hiện khi truyền callback).
class RoleAssignmentCard extends StatelessWidget {
  final RoleAssignmentModel assignment;
  final List<PermissionCatalogModel> catalog;
  final VoidCallback? onCustomize;

  /// Chỉ hiện nút khi assignment có chỉnh riêng.
  final VoidCallback? onReset;

  /// Chỉ vai trò tạm.
  final VoidCallback? onEditPeriod;
  final VoidCallback? onRevoke;

  /// Workspace gốc của nhân sự: khác workspace của vai trò → badge riêng.
  final String? homeWorkspaceId;

  const RoleAssignmentCard({
    super.key,
    required this.assignment,
    required this.catalog,
    this.onCustomize,
    this.onReset,
    this.onEditPeriod,
    this.onRevoke,
    this.homeWorkspaceId,
  });

  String _temporaryLabel() {
    final format = DateFormat('dd/MM');
    final to = assignment.expiresAt != null
        ? format.format(assignment.expiresAt!.toLocal())
        : '';
    if (assignment.status == 'upcoming' && assignment.startsAt != null) {
      return t('startsFromTo', {
        'from': format.format(assignment.startsAt!.toLocal()),
        'to': to,
      });
    }
    return t('temporaryUntil', {'date': to});
  }

  @override
  Widget build(BuildContext context) {
    final selection = assignment.selection;
    final total = catalog.fold<int>(0, (sum, m) => sum + m.actions.length);
    final granted = catalog.fold<int>(
      0,
      (sum, m) =>
          sum +
          m.actions.where((a) => selection[m.module]?[a.key] == true).length,
    );
    final note = assignment.note?.trim();
    final customKeys = assignment.customKeys;
    final isOtherWorkspace =
        homeWorkspaceId != null && assignment.workspace.id != homeWorkspaceId;

    return Container(
      decoration: BoxDecoration(
        color: DefaultColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DefaultColors.border),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
          leading: Icon(
            Icons.admin_panel_settings_outlined,
            color: assignment.roleIsActive
                ? DefaultColors.primary
                : DefaultColors.disabled,
          ),
          title: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                assignment.roleName,
                style: const TextStyle(
                  fontSize: FontSizes.standard,
                  fontWeight: FontWeight.bold,
                  color: DefaultColors.textPrimary,
                ),
              ),
              if (assignment.isPrimary)
                AppBadge(text: t('primary'), color: DefaultColors.primary)
              else
                AppBadge(text: _temporaryLabel(), color: DefaultColors.info),
              if (!assignment.roleIsActive)
                AppBadge(
                  text: t('roleAssignmentInactiveBadge'),
                  color: DefaultColors.textSecondary,
                ),
              if (isOtherWorkspace)
                AppBadge(
                  text: assignment.workspace.name,
                  color: DefaultColors.secondary,
                ),
              if (customKeys.isNotEmpty)
                AppBadge(
                  text: t('customCount', {'count': '${customKeys.length}'}),
                  color: DefaultColors.secondary,
                ),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              [
                if (!isOtherWorkspace) assignment.workspace.name,
                t('permissionCount', {
                  'granted': '$granted',
                  'total': '$total',
                }),
              ].join(' · '),
              style: const TextStyle(
                fontSize: FontSizes.small,
                color: DefaultColors.textSecondary,
              ),
            ),
          ),
          children: [
            PermissionMatrix(
              catalog: catalog,
              value: selection,
              readOnly: true,
              customKeys: customKeys,
            ),
            if (note != null && note.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                note,
                style: const TextStyle(
                  fontSize: FontSizes.standard,
                  color: DefaultColors.textSecondary,
                ),
              ),
            ],
            if (onCustomize != null) ...[
              const SizedBox(height: 12),
              AppButton(
                text: t('customizePermissions'),
                type: AppButtonType.outline,
                icon: const Icon(Icons.tune_rounded, size: 18),
                onPressed: onCustomize,
              ),
            ],
            if (onReset != null && customKeys.isNotEmpty) ...[
              const SizedBox(height: 8),
              AppButton(
                text: t('resetToRole'),
                type: AppButtonType.outline,
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                onPressed: onReset,
              ),
            ],
            if (onEditPeriod != null) ...[
              const SizedBox(height: 8),
              AppButton(
                text: t('editPeriod'),
                type: AppButtonType.outline,
                icon: const Icon(Icons.event_outlined, size: 18),
                onPressed: onEditPeriod,
              ),
            ],
            if (onRevoke != null) ...[
              const SizedBox(height: 8),
              AppButton(
                text: t('revokeRole'),
                type: AppButtonType.outline,
                icon: const Icon(
                  Icons.person_remove_outlined,
                  size: 18,
                  color: DefaultColors.danger,
                ),
                onPressed: onRevoke,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
