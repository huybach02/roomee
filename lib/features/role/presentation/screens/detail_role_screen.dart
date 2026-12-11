import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/screens/loading_screen.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/features/role/data/models/role_assignment_model.dart';
import 'package:roomee/features/role/data/models/role_model.dart';
import 'package:roomee/features/role/data/role_assignment_repository.dart';
import 'package:roomee/features/role/presentation/bloc/permission_catalog_cubit.dart';
import 'package:roomee/features/role/presentation/bloc/role_bloc.dart';
import 'package:roomee/features/role/presentation/widgets/delete_role_dialog.dart';
import 'package:roomee/features/role/presentation/widgets/permission_matrix.dart';
import 'package:roomee/features/staff/data/staff_repository.dart';
import 'package:roomee/utils/function_helper.dart';

/// Chi tiết vai trò: thông tin + quyền + người đang giữ (chỉ xem).
/// Cần `RoleBloc` và `PermissionCatalogCubit` phía trên.
class DetailRoleScreen extends StatefulWidget {
  final String workspaceId;
  final RoleModel role;
  final IRoleAssignmentRepository? roleAssignmentRepository;
  final IStaffRepository? staffRepository;

  const DetailRoleScreen({
    super.key,
    required this.workspaceId,
    required this.role,
    this.roleAssignmentRepository,
    this.staffRepository,
  });

  @override
  State<DetailRoleScreen> createState() => _DetailRoleScreenState();
}

class _DetailRoleScreenState extends State<DetailRoleScreen> {
  bool _isLoading = false;
  bool _hasChanges = false;
  late RoleModel _role;
  late Future<List<RoleAssignmentModel>> _holdersFuture;

  @override
  void initState() {
    super.initState();
    _role = widget.role;
    _holdersFuture = _loadHolders();
  }

  Future<List<RoleAssignmentModel>> _loadHolders() {
    return (widget.roleAssignmentRepository ?? RoleAssignmentRepository())
        .getRoleHolders(widget.workspaceId, _role.id);
  }

  /// Mở chi tiết nhân sự (tab Vai trò & quyền) tại workspace gốc của họ.
  Future<void> _openHolder(RoleHolderUserModel user) async {
    final staffId = user.staffId;
    final homeWorkspaceId = user.homeWorkspace?.id;
    if (staffId == null || homeWorkspaceId == null) return;

    LoadingScreen.show(context);
    try {
      final staff = await (widget.staffRepository ?? StaffRepository())
          .getStaffById(homeWorkspaceId, staffId);
      if (!mounted) return;
      LoadingScreen.hide(context);
      final changed = await context.push<bool>(
        AppRoutes.staffDetail,
        extra: {
          'workspaceId': homeWorkspaceId,
          'staff': staff,
          'initialTabIndex': 1,
        },
      );
      if (changed == true && mounted) {
        setState(() => _holdersFuture = _loadHolders());
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingScreen.hide(context);
      AppNotification.showError(context, e.message);
    }
  }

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
    DeleteRoleDialog.request(
      context,
      workspaceId: widget.workspaceId,
      role: _role,
    );
  }

  void _handleToggleStatus(bool isActive) {
    DeleteRoleDialog.requestToggleStatus(
      context,
      workspaceId: widget.workspaceId,
      role: _role,
      isActive: isActive,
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

  Widget _buildStatusRow() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        children: [
          const Icon(
            Icons.toggle_on_outlined,
            size: 18,
            color: DefaultColors.textSecondary,
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 130,
            child: Text(
              t('fields.roleStatus'),
              style: const TextStyle(
                fontSize: FontSizes.standard,
                color: DefaultColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: Row(
              children: [
                AppBadge(
                  text: t(
                    _role.isActive ? 'roleStatusActive' : 'roleStatusInactive',
                  ),
                  color: _role.isActive
                      ? DefaultColors.success
                      : DefaultColors.textSecondary,
                ),
                const Spacer(),
                SizedBox(
                  height: 32,
                  child: Transform.scale(
                    scale: 0.8,
                    child: Switch(
                      value: _role.isActive,
                      activeTrackColor: DefaultColors.primary,
                      activeThumbColor: DefaultColors.white,
                      inactiveThumbColor: DefaultColors.white,
                      inactiveTrackColor: DefaultColors.disabled,
                      trackOutlineColor: WidgetStateProperty.resolveWith(
                        (_) => Colors.transparent,
                      ),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      onChanged: _handleToggleStatus,
                    ),
                  ),
                ),
              ],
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

  Widget _buildHolderTile(RoleAssignmentModel holder) {
    final user = holder.user;
    if (user == null) return const SizedBox.shrink();
    final home = user.homeWorkspace;
    final fromOtherWorkspace = home != null && home.id != widget.workspaceId;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _openHolder(user),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            AppAvatar(
              initials: user.displayName.isNotEmpty
                  ? user.displayName[0].toUpperCase()
                  : '?',
              color: DefaultColors.primary,
              size: 36,
              borderRadius: 10,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.displayName,
                    style: const TextStyle(
                      fontSize: FontSizes.standard,
                      fontWeight: FontWeight.w600,
                      color: DefaultColors.textPrimary,
                    ),
                  ),
                  if (fromOtherWorkspace)
                    Text(
                      home.name,
                      style: const TextStyle(
                        fontSize: FontSizes.small,
                        color: DefaultColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            if (holder.isPrimary)
              AppBadge(text: t('primary'), color: DefaultColors.primary),
            const Icon(
              Icons.chevron_right_rounded,
              color: DefaultColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHolders() {
    return FutureBuilder<List<RoleAssignmentModel>>(
      future: _holdersFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(
              child: CircularProgressIndicator(color: DefaultColors.primary),
            ),
          );
        }
        if (snapshot.hasError) {
          final error = snapshot.error;
          return AppEmptyState(
            icon: Icons.error_outline_rounded,
            iconColor: DefaultColors.danger,
            title: error is ApiException ? error.message : error.toString(),
            action: SizedBox(
              width: 140,
              child: AppButton(
                text: t('retry'),
                type: AppButtonType.outline,
                onPressed: () =>
                    setState(() => _holdersFuture = _loadHolders()),
              ),
            ),
          );
        }
        final holders = snapshot.data ?? const [];
        return _buildSection(
          title: t('roleHolders', {'count': '${holders.length}'}),
          children: holders.isEmpty
              ? [
                  Text(
                    t('noRoleHolders'),
                    style: const TextStyle(
                      fontSize: FontSizes.standard,
                      color: DefaultColors.textSecondary,
                    ),
                  ),
                ]
              : holders.map(_buildHolderTile).toList(),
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
          context.pop(state.result);
        } else if (state is RoleDeleteInUse && state.id == _role.id) {
          DeleteRoleDialog.confirmForce(
            context,
            state: state,
            roleName: _role.name,
          );
        } else if (state is RoleToggleStatusSuccess &&
            state.role.id == _role.id) {
          setState(() {
            _role = state.role;
            _hasChanges = true;
          });
          AppNotification.showSuccess(context, t('roleStatusUpdateSuccess'));
        } else if (state is RoleDeactivateInUse && state.id == _role.id) {
          DeleteRoleDialog.confirmForceDeactivate(
            context,
            state: state,
            roleName: _role.name,
          );
        } else if (state is RoleFailure) {
          AppNotification.showError(context, state.message);
        }
      },
      child: PopScope(
        canPop: !_hasChanges,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) context.pop(true);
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
                onPressed: () => context.pop(_hasChanges ? true : null),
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
                        _buildStatusRow(),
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
                    const SizedBox(height: 16),
                    _buildHolders(),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
