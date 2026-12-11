import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/features/role/data/models/permission_catalog_model.dart';
import 'package:roomee/features/role/data/models/role_assignment_model.dart';
import 'package:roomee/features/role/presentation/widgets/permission_matrix.dart';

/// Card 1 phân công vai trò: thu gọn = tóm tắt, mở rộng = bảng quyền chỉ xem.
class RoleAssignmentCard extends StatelessWidget {
  final RoleAssignmentModel assignment;
  final List<PermissionCatalogModel> catalog;

  const RoleAssignmentCard({
    super.key,
    required this.assignment,
    required this.catalog,
  });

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
          leading: const Icon(
            Icons.admin_panel_settings_outlined,
            color: DefaultColors.primary,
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
                AppBadge(text: t('primary'), color: DefaultColors.primary),
            ],
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${assignment.workspace.name} · '
              '${t('permissionCount', {'granted': '$granted', 'total': '$total'})}',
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
          ],
        ),
      ),
    );
  }
}
