import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/features/role/data/models/permission_catalog_model.dart';
import 'package:roomee/features/role/data/models/role_assignment_model.dart';
import 'package:roomee/features/role/presentation/bloc/permission_catalog_cubit.dart';
import 'package:roomee/features/role/presentation/bloc/staff_role_bloc.dart';
import 'package:roomee/features/role/presentation/widgets/effective_permission_card.dart';
import 'package:roomee/features/role/presentation/widgets/role_assignment_card.dart';

/// Tab "Vai trò & quyền" trong chi tiết nhân sự (chỉ chủ trọ).
/// Cần `StaffRoleBloc` và `PermissionCatalogCubit` phía trên.
class StaffRoleTab extends StatefulWidget {
  /// Workspace gốc của nhân sự.
  final String workspaceId;
  final String staffId;
  final VoidCallback onAssignPrimaryRole;

  const StaffRoleTab({
    super.key,
    required this.workspaceId,
    required this.staffId,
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

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          fontSize: FontSizes.small,
          fontWeight: FontWeight.bold,
          color: DefaultColors.textSecondary,
        ),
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
    return RefreshIndicator(
      color: DefaultColors.primary,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          EffectivePermissionCard(effective: data.effective, catalog: catalog),
          _buildSectionTitle(t('primaryRole')),
          if (primary != null)
            RoleAssignmentCard(assignment: primary, catalog: catalog)
          else
            _buildNoPrimaryRole(),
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
        return BlocBuilder<StaffRoleBloc, StaffRoleState>(
          builder: (context, state) {
            if (state is StaffRoleFailure) {
              return _buildError(state.message, _load);
            }
            if (state is StaffRoleLoaded && catalog != null) {
              return _buildContent(state.data, catalog);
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
