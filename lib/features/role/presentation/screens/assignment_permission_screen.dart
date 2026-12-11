import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/screens/loading_screen.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_confirm_dialog.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/features/role/data/models/permission_catalog_model.dart';
import 'package:roomee/features/role/data/models/role_assignment_model.dart';
import 'package:roomee/features/role/data/models/role_model.dart';
import 'package:roomee/features/role/data/role_assignment_repository.dart';
import 'package:roomee/features/role/presentation/widgets/permission_matrix.dart';

/// Chỉnh quyền riêng của 1 assignment. Lưu xong `pop(true)`.
class AssignmentPermissionScreen extends StatefulWidget {
  final RoleAssignmentModel assignment;
  final List<PermissionCatalogModel> catalog;
  final IRoleAssignmentRepository? repository;

  const AssignmentPermissionScreen({
    super.key,
    required this.assignment,
    required this.catalog,
    this.repository,
  });

  @override
  State<AssignmentPermissionScreen> createState() =>
      _AssignmentPermissionScreenState();
}

class _AssignmentPermissionScreenState
    extends State<AssignmentPermissionScreen> {
  late final IRoleAssignmentRepository _repository;
  late final RolePermissions _initial;
  late RolePermissions _selection;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? RoleAssignmentRepository();
    _initial = widget.assignment.selection;
    _selection = widget.assignment.selection;
  }

  bool _isOn(RolePermissions value, String module, String action) =>
      value[module]?[action] == true;

  /// Cùng công thức BE `buildAssignmentPermissions`: khác vai trò = riêng.
  Set<String> get _customKeys => {
    for (final m in widget.catalog)
      for (final a in m.actions)
        if (_isOn(_selection, m.module, a.key) !=
            _isOn(widget.assignment.rolePermissions, m.module, a.key))
          '${m.module}.${a.key}',
  };

  bool get _isDirty => widget.catalog.any(
    (m) => m.actions.any(
      (a) =>
          _isOn(_selection, m.module, a.key) !=
          _isOn(_initial, m.module, a.key),
    ),
  );

  Future<void> _confirmDiscard() async {
    final discard = await AppConfirmDialog.show(
      context,
      title: t('discardChangesTitle'),
      message: t('discardChangesConfirm'),
      confirmText: t('discard'),
      isDanger: true,
    );
    if (discard == true && mounted) context.pop();
  }

  Future<void> _save() async {
    setState(() => _isLoading = true);
    try {
      await _repository.updatePermissions(
        widget.assignment.workspace.id,
        widget.assignment.id,
        _selection,
      );
      if (!mounted) return;
      AppNotification.showSuccess(context, t('roleAssignmentUpdateSuccess'));
      context.pop(true);
    } on ApiException catch (e) {
      if (mounted) AppNotification.showError(context, e.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final assignment = widget.assignment;
    return PopScope(
      canPop: !_isDirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_isLoading) _confirmDiscard();
      },
      child: LoadingOverlay(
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
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            title: Text(
              '${assignment.roleName} · ${assignment.workspace.name}',
              style: const TextStyle(
                color: DefaultColors.primary,
                fontSize: FontSizes.medium,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  t('customizedHint'),
                  style: const TextStyle(
                    fontSize: FontSizes.standard,
                    color: DefaultColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                PermissionMatrix(
                  catalog: widget.catalog,
                  value: _selection,
                  customKeys: _customKeys,
                  onChanged: (value) => setState(() => _selection = value),
                ),
                const SizedBox(height: 32),
                AppButton(text: t('common.saveChanges'), onPressed: _save),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
