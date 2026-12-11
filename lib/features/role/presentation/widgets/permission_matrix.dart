import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/features/role/data/models/permission_catalog_model.dart';
import 'package:roomee/features/role/data/models/role_model.dart';

/// Bảng tick quyền `module → action` theo catalog BE.
///
/// Quy tắc: tick `create/edit/delete` → tự tick `view`;
/// bỏ `view` → bỏ toàn bộ action của module đó.
class PermissionMatrix extends StatelessWidget {
  static const String viewAction = 'view';

  final List<PermissionCatalogModel> catalog;
  final RolePermissions value;
  final ValueChanged<RolePermissions>? onChanged;
  final bool readOnly;

  final Set<String> customKeys;

  const PermissionMatrix({
    super.key,
    required this.catalog,
    required this.value,
    this.onChanged,
    this.readOnly = false,
    this.customKeys = const {},
  });

  /// Trả về bản sao [value] sau khi đổi 1 action, đã áp quy tắc `view`.
  static RolePermissions toggle(
    RolePermissions value,
    PermissionCatalogModel module,
    String action,
    bool checked,
  ) {
    final next = _copy(value);
    final actions = next.putIfAbsent(module.module, () => {});
    if (action == viewAction && !checked) {
      for (final a in module.actions) {
        actions[a.key] = false;
      }
    } else {
      actions[action] = checked;
      if (checked) actions[viewAction] = true;
    }
    return next;
  }

  /// Bật / tắt toàn bộ action của 1 module.
  static RolePermissions toggleAll(
    RolePermissions value,
    PermissionCatalogModel module,
    bool checked,
  ) {
    final next = _copy(value);
    next[module.module] = {for (final a in module.actions) a.key: checked};
    return next;
  }

  static RolePermissions _copy(RolePermissions value) => {
    for (final entry in value.entries)
      entry.key: Map<String, bool>.from(entry.value),
  };

  bool _isOn(String module, String action) => value[module]?[action] == true;

  Widget _buildActionLabel(
    PermissionCatalogModel module,
    PermissionActionModel a, {
    required Color textColor,
  }) {
    final isCustom = customKeys.contains('${module.module}.${a.key}');
    return Expanded(
      child: Wrap(
        spacing: 6,
        runSpacing: 2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            a.label,
            style: TextStyle(fontSize: FontSizes.standard, color: textColor),
          ),
          if (isCustom)
            AppBadge(text: t('customized'), color: DefaultColors.secondary),
        ],
      ),
    );
  }

  Widget _buildActionItem(
    PermissionCatalogModel module,
    PermissionActionModel a,
  ) {
    final checked = _isOn(module.module, a.key);

    if (readOnly) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(
              checked ? Icons.check_circle_rounded : Icons.cancel_outlined,
              size: 20,
              color: checked ? DefaultColors.success : DefaultColors.disabled,
            ),
            const SizedBox(width: 8),
            _buildActionLabel(
              module,
              a,
              textColor: checked
                  ? DefaultColors.textPrimary
                  : DefaultColors.textSecondary,
            ),
          ],
        ),
      );
    }

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => onChanged?.call(toggle(value, module, a.key, !checked)),
      child: Row(
        children: [
          Checkbox(
            value: checked,
            activeColor: DefaultColors.primary,
            visualDensity: const VisualDensity(horizontal: -2),
            onChanged: (v) =>
                onChanged?.call(toggle(value, module, a.key, v ?? false)),
          ),
          _buildActionLabel(module, a, textColor: DefaultColors.textPrimary),
        ],
      ),
    );
  }

  Widget _buildModuleCard(PermissionCatalogModel module) {
    final grantedCount = module.actions
        .where((a) => _isOn(module.module, a.key))
        .length;
    final allChecked = grantedCount == module.actions.length;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
      decoration: BoxDecoration(
        color: DefaultColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DefaultColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  module.label,
                  style: const TextStyle(
                    fontSize: FontSizes.standard,
                    fontWeight: FontWeight.bold,
                    color: DefaultColors.primary,
                  ),
                ),
              ),
              if (readOnly)
                Text(
                  t('permissionCount', {
                    'granted': '$grantedCount',
                    'total': '${module.actions.length}',
                  }),
                  style: const TextStyle(
                    fontSize: FontSizes.small,
                    color: DefaultColors.textSecondary,
                  ),
                )
              else
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () =>
                      onChanged?.call(toggleAll(value, module, !allChecked)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        t('selectAll'),
                        style: const TextStyle(
                          fontSize: FontSizes.small,
                          color: DefaultColors.textSecondary,
                        ),
                      ),
                      Checkbox(
                        value: allChecked,
                        activeColor: DefaultColors.primary,
                        onChanged: (v) => onChanged?.call(
                          toggleAll(value, module, v ?? false),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const Divider(height: 12, color: DefaultColors.border),
          for (var i = 0; i < module.actions.length; i += 2)
            Row(
              children: [
                Expanded(child: _buildActionItem(module, module.actions[i])),
                const SizedBox(width: 8),
                Expanded(
                  child: i + 1 < module.actions.length
                      ? _buildActionItem(module, module.actions[i + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < catalog.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          _buildModuleCard(catalog[i]),
        ],
      ],
    );
  }
}
