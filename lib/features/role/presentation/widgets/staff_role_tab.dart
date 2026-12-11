import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/bloc/active_workspace/active_workspace_cubit.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/screens/loading_screen.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_confirm_dialog.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/features/role/data/models/permission_catalog_model.dart';
import 'package:roomee/features/role/data/models/role_assignment_model.dart';
import 'package:roomee/features/role/presentation/bloc/permission_catalog_cubit.dart';
import 'package:roomee/features/role/presentation/bloc/staff_role_bloc.dart';
import 'package:roomee/features/role/presentation/widgets/assign_role_sheet.dart';
import 'package:roomee/features/role/presentation/widgets/effective_permission_card.dart';
import 'package:roomee/features/role/presentation/widgets/role_assignment_card.dart';

/// Tab "Vai trò & quyền" trong chi tiết nhân sự (chỉ chủ trọ).
/// Cần `StaffRoleBloc` và `PermissionCatalogCubit` phía trên.
class StaffRoleTab extends StatefulWidget {
  /// Workspace gốc của nhân sự.
  final String workspaceId;
  final String staffId;
  final String userId;
  final String staffName;
  final VoidCallback onAssignPrimaryRole;

  const StaffRoleTab({
    super.key,
    required this.workspaceId,
    required this.staffId,
    required this.userId,
    required this.staffName,
    required this.onAssignPrimaryRole,
  });

  @override
  State<StaffRoleTab> createState() => _StaffRoleTabState();
}

class _StaffRoleTabState extends State<StaffRoleTab> {
  @override
  void initState() {
    super.initState();
    // Tải khi mở tab lần đầu; quay lại tab thì giữ dữ liệu cũ.
    if (context.read<StaffRoleBloc>().state is StaffRoleInitial) _load();
  }

  void _load() {
    context.read<StaffRoleBloc>().add(
      StaffRoleLoadEvent(
        workspaceId: widget.workspaceId,
        staffId: widget.staffId,
      ),
    );
  }

  Future<void> _refresh() async {
    final bloc = context.read<StaffRoleBloc>();
    _load();
    await bloc.stream.firstWhere(
      (s) => s is StaffRoleLoaded || s is StaffRoleFailure,
    );
  }

  Future<void> _openCustomize(
    RoleAssignmentModel assignment,
    List<PermissionCatalogModel> catalog,
  ) async {
    final saved = await context.push<bool>(
      AppRoutes.assignmentPermission,
      extra: {'assignment': assignment, 'catalog': catalog},
    );
    if (saved == true && mounted) _load();
  }

  Future<void> _confirmReset(RoleAssignmentModel assignment) async {
    final confirmed = await AppConfirmDialog.show(
      context,
      title: t('resetToRole'),
      message: t('resetToRoleConfirm', {'role': assignment.roleName}),
    );
    if (confirmed != true || !mounted) return;
    context.read<StaffRoleBloc>().add(
      StaffRoleResetEvent(
        workspaceId: assignment.workspace.id,
        assignmentId: assignment.id,
      ),
    );
  }

  List<WorkspaceBriefModel> _ownerWorkspaces() {
    try {
      final state = context.read<ActiveWorkspaceCubit>().state;
      final ownerId = state.findById(widget.workspaceId)?.userId;
      return [
        for (final ws in state.workspaces)
          if (ws.userId == ownerId)
            WorkspaceBriefModel(id: ws.id, name: ws.name, code: ws.code),
      ];
    } on ProviderNotFoundException {
      return const [];
    }
  }

  Future<void> _openAssignSheet(
    StaffRoleAssignmentsModel data,
    List<PermissionCatalogModel> catalog, {
    RoleAssignmentModel? assignment,
  }) async {
    final saved = await AssignRoleSheet.show(
      context,
      AssignRoleSheet(
        userId: widget.userId,
        staffName: widget.staffName,
        workspaces: _ownerWorkspaces(),
        initialWorkspaceId: widget.workspaceId,
        heldRoleIds: {for (final a in data.assignments) a.roleId},
        catalog: catalog,
        assignment: assignment,
      ),
    );
    if (saved == true && mounted) _load();
  }

  Future<void> _confirmRevoke(RoleAssignmentModel assignment) async {
    final confirmed = await AppConfirmDialog.show(
      context,
      title: t('revokeRole'),
      message: t('revokeRoleConfirm', {
        'role': assignment.roleName,
        'name': widget.staffName,
      }),
      confirmText: t('revoke'),
      isDanger: true,
    );
    if (confirmed != true || !mounted) return;
    context.read<StaffRoleBloc>().add(
      StaffRoleRevokeEvent(
        workspaceId: assignment.workspace.id,
        assignmentId: assignment.id,
      ),
    );
  }

  Widget _buildError(String message, VoidCallback onRetry) {
    return AppEmptyState(
      icon: Icons.error_outline_rounded,
      iconColor: DefaultColors.danger,
      title: message,
      action: SizedBox(
        width: 140,
        child: AppButton(
          text: t('retry'),
          type: AppButtonType.outline,
          onPressed: onRetry,
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, {Widget? action}) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: const TextStyle(
                fontSize: FontSizes.small,
                fontWeight: FontWeight.bold,
                color: DefaultColors.textSecondary,
              ),
            ),
          ),
          ?action,
        ],
      ),
    );
  }

  Widget _buildNoPrimaryRole() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: DefaultColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DefaultColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            t('noPrimaryRole'),
            style: const TextStyle(
              fontSize: FontSizes.standard,
              color: DefaultColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          AppButton(
            text: t('assignPrimaryRole'),
            type: AppButtonType.outline,
            onPressed: widget.onAssignPrimaryRole,
          ),
        ],
      ),
    );
  }

  Widget _buildContent(
    StaffRoleAssignmentsModel data,
    List<PermissionCatalogModel> catalog,
  ) {
    final primary = data.primary;
    final temporaries = data.assignments.where((a) => !a.isPrimary).toList();
    final primaryWorkspaceIds = {
      for (final a in data.assignments)
        if (a.isPrimary) a.workspace.id,
    };
    return RefreshIndicator(
      color: DefaultColors.primary,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          EffectivePermissionCard(
            effective: data.effective,
            catalog: catalog,
            temporaryWorkspaceIds: {
              for (final e in data.effective)
                if (!primaryWorkspaceIds.contains(e.workspace.id))
                  e.workspace.id,
            },
          ),
          _buildSectionTitle(t('primaryRole')),
          if (primary != null)
            RoleAssignmentCard(
              assignment: primary,
              catalog: catalog,
              onCustomize: () => _openCustomize(primary, catalog),
              onReset: () => _confirmReset(primary),
            )
          else
            _buildNoPrimaryRole(),
          _buildSectionTitle(
            t('temporaryRoles'),
            action: TextButton.icon(
              onPressed: () => _openAssignSheet(data, catalog),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(t('assignTemporary')),
              style: TextButton.styleFrom(
                foregroundColor: DefaultColors.primary,
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
          if (temporaries.isEmpty)
            Text(
              t('noTemporaryRoles'),
              style: const TextStyle(
                fontSize: FontSizes.standard,
                color: DefaultColors.textHint,
              ),
            ),
          for (final assignment in temporaries) ...[
            RoleAssignmentCard(
              assignment: assignment,
              catalog: catalog,
              homeWorkspaceId: widget.workspaceId,
              onCustomize: () => _openCustomize(assignment, catalog),
              onReset: () => _confirmReset(assignment),
              onEditPeriod: () =>
                  _openAssignSheet(data, catalog, assignment: assignment),
              onRevoke: () => _confirmRevoke(assignment),
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PermissionCatalogCubit, PermissionCatalogState>(
      builder: (context, catalogState) {
        if (catalogState.error != null) {
          return _buildError(
            catalogState.error!,
            () => context.read<PermissionCatalogCubit>().load(),
          );
        }
        final catalog = catalogState.catalog;
        return BlocConsumer<StaffRoleBloc, StaffRoleState>(
          listener: (context, state) {
            if (state is StaffRoleActionSuccess) {
              AppNotification.showSuccess(context, state.message);
            } else if (state is StaffRoleActionFailure) {
              AppNotification.showError(context, state.message);
            }
          },
          builder: (context, state) {
            if (state is StaffRoleFailure) {
              return _buildError(state.message, _load);
            }
            if (state is StaffRoleLoaded && catalog != null) {
              return LoadingOverlay(
                isLoading: state is StaffRoleActionInProgress,
                child: _buildContent(state.data, catalog),
              );
            }
            return const Center(
              child: CircularProgressIndicator(color: DefaultColors.primary),
            );
          },
        );
      },
    );
  }
}
