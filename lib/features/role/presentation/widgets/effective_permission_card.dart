import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/features/role/data/models/permission_catalog_model.dart';
import 'package:roomee/features/role/data/models/role_assignment_model.dart';

/// Khối "Quyền thực tế": quyền đã merge của nhân sự theo từng workspace (chỉ xem).
class EffectivePermissionCard extends StatelessWidget {
  final List<EffectivePermissionModel> effective;
  final List<PermissionCatalogModel> catalog;

  final Set<String> temporaryWorkspaceIds;

  const EffectivePermissionCard({
    super.key,
    required this.effective,
    required this.catalog,
    this.temporaryWorkspaceIds = const {},
  });

  /// "Phòng trọ: Xem · Sửa" — module không có quyền nào thì bỏ qua.
  List<Widget> _buildModuleLines(EffectivePermissionModel entry) {
    final lines = <Widget>[];
    for (final module in catalog) {
      final granted = module.actions
          .where((a) => entry.permissions.contains('${module.module}.${a.key}'))
          .toList();
      if (granted.isEmpty) continue;

      final actions = granted.length == module.actions.length
          ? t('fullAccess')
          : granted.map((a) => a.label).join(' · ');
      lines.add(
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${module.label}: ',
                  style: const TextStyle(color: DefaultColors.textSecondary),
                ),
                TextSpan(
                  text: actions,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: DefaultColors.textPrimary,
                  ),
                ),
              ],
            ),
            style: const TextStyle(fontSize: FontSizes.standard),
          ),
        ),
      );
    }
    return lines;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: DefaultColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DefaultColors.border),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: effective.length <= 1,
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding: const EdgeInsets.symmetric(horizontal: 16),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          title: Text(
            t('effectivePermissions'),
            style: const TextStyle(
              fontSize: FontSizes.standard,
              fontWeight: FontWeight.bold,
              color: DefaultColors.primary,
            ),
          ),
          children: effective.isEmpty
              ? [
                  Text(
                    t('noPermissions'),
                    style: const TextStyle(
                      fontSize: FontSizes.standard,
                      color: DefaultColors.textSecondary,
                    ),
                  ),
                ]
              : [
                  for (var i = 0; i < effective.length; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          effective[i].workspace.name,
                          style: const TextStyle(
                            fontSize: FontSizes.standard,
                            fontWeight: FontWeight.bold,
                            color: DefaultColors.textPrimary,
                          ),
                        ),
                        if (temporaryWorkspaceIds.contains(
                          effective[i].workspace.id,
                        ))
                          AppBadge(
                            text: t('temporary'),
                            color: DefaultColors.info,
                          ),
                      ],
                    ),
                    ..._buildModuleLines(effective[i]),
                  ],
                ],
        ),
      ),
    );
  }
}
