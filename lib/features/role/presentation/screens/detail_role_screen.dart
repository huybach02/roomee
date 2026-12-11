import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/screens/loading_screen.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_confirm_dialog.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/features/role/data/models/role_model.dart';
import 'package:roomee/features/role/presentation/bloc/permission_catalog_cubit.dart';
import 'package:roomee/features/role/presentation/bloc/role_bloc.dart';
import 'package:roomee/features/role/presentation/widgets/permission_matrix.dart';
import 'package:roomee/utils/function_helper.dart';

/// Chi tiết vai trò: thông tin + quyền (chỉ xem). Cần `RoleBloc` và `PermissionCatalogCubit` phía trên.
class DetailRoleScreen extends StatefulWidget {
  final String workspaceId;
  final RoleModel role;

  const DetailRoleScreen({
    super.key,
    required this.workspaceId,
    required this.role,
  });

  @override
  State<DetailRoleScreen> createState() => _DetailRoleScreenState();
}

class _DetailRoleScreenState extends State<DetailRoleScreen> {
  bool _isLoading = false;

  RoleModel get _role => widget.role;

  Future<void> _openEdit() async {
    final result = await context.push<bool>(
      AppRoutes.roleForm,
      extra: {'workspaceId': widget.workspaceId, 'role': _role},
    );
    if (result == true && mounted) {
      context.pop(true);
    }
  }

  void _confirmDelete() {
    AppConfirmDialog.show(
      context,
      title: t('deleteConfirmTitle'),
      message: t('deleteRoleConfirm', {'name': _role.name}),
      confirmText: t('actionDelete'),
      isDanger: true,
      onConfirm: () {
        context.read<RoleBloc>().add(
          RoleDeleteEvent(workspaceId: widget.workspaceId, id: _role.id),
        );
      },
    );
  }

  Widget _buildSection({
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: DefaultColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DefaultColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: FontSizes.standard,
              fontWeight: FontWeight.bold,
              color: DefaultColors.primary,
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: DefaultColors.border),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, {IconData? icon}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: DefaultColors.textSecondary),
            const SizedBox(width: 8),
          ],
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: FontSizes.standard,
                color: DefaultColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value.isNotEmpty ? value : '-',
              style: const TextStyle(
                fontSize: FontSizes.standard,
                fontWeight: FontWeight.w600,
                color: DefaultColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissions() {
    return BlocBuilder<PermissionCatalogCubit, PermissionCatalogState>(
      builder: (context, state) {
        if (state.error != null) {
          return AppEmptyState(
            icon: Icons.error_outline_rounded,
            iconColor: DefaultColors.danger,
            title: state.error!,
            action: SizedBox(
              width: 140,
              child: AppButton(
                text: t('retry'),
                type: AppButtonType.outline,
                onPressed: () => context.read<PermissionCatalogCubit>().load(),
              ),
            ),
          );
        }
        if (state.catalog == null) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: CircularProgressIndicator(color: DefaultColors.primary),
            ),
          );
        }
        return PermissionMatrix(
          catalog: state.catalog!,
          value: _role.permissions,
          readOnly: true,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<RoleBloc, RoleState>(
      listener: (context, state) {
        setState(() {
          _isLoading = state is RoleLoading;
        });

        if (state is RoleDeleteSuccess && state.id == _role.id) {
          AppNotification.showSuccess(context, t('roleDeleteSuccess'));
          context.pop(true);
        } else if (state is RoleFailure) {
          AppNotification.showError(context, state.message);
        }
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
              onPressed: () => context.pop(),
            ),
            title: Text(
              t('roleDetailTitle'),
              style: const TextStyle(
                color: DefaultColors.primary,
                fontSize: FontSizes.medium,
                fontWeight: FontWeight.bold,
              ),
            ),
            actions: [
              IconButton(
                icon: const Icon(
                  Icons.edit_outlined,
                  color: DefaultColors.primary,
                ),
                tooltip: t('actionEdit'),
                onPressed: _openEdit,
              ),
              IconButton(
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: DefaultColors.danger,
                ),
                tooltip: t('actionDelete'),
                onPressed: _confirmDelete,
              ),
            ],
          ),
          body: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSection(
                    title: t('basicInfo'),
                    children: [
                      _buildInfoRow(
                        t('fields.roleName'),
                        _role.name,
                        icon: Icons.admin_panel_settings_outlined,
                      ),
                      _buildInfoRow(
                        t('fields.roleDescription'),
                        _role.description?.trim() ?? '',
                        icon: Icons.notes_outlined,
                      ),
                      _buildInfoRow(
                        t('createdAtLabel'),
                        FunctionHelper.formatDateTime(_role.createdAt),
                        icon: Icons.calendar_today_outlined,
                      ),
                      _buildInfoRow(
                        t('updatedAtLabel'),
                        FunctionHelper.formatDateTime(_role.updatedAt),
                        icon: Icons.history_outlined,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    t('rolePermissions'),
                    style: const TextStyle(
                      fontSize: FontSizes.standardUp,
                      fontWeight: FontWeight.bold,
                      color: DefaultColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildPermissions(),
                  const SizedBox(height: 24),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
