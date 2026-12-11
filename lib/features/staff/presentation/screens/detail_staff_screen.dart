import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/permission/permission_extension.dart';
import 'package:roomee/core/permission/permission_gate.dart';
import 'package:roomee/core/permission/permission_keys.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/features/role/presentation/widgets/staff_role_tab.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

/// Chi tiết nhân sự. Chủ trọ thấy thêm tab "Vai trò & quyền"
/// (cần `StaffRoleBloc` + `PermissionCatalogCubit` phía trên).
class DetailStaffScreen extends StatefulWidget {
  final String workspaceId;
  final StaffModel staff;
  final int initialTabIndex;

  const DetailStaffScreen({
    super.key,
    required this.workspaceId,
    required this.staff,
    this.initialTabIndex = 0,
  });

  @override
  State<DetailStaffScreen> createState() => _DetailStaffScreenState();
}

class _DetailStaffScreenState extends State<DetailStaffScreen> {
  late StaffModel _staff;
  late final bool _isOwner;

  @override
  void initState() {
    super.initState();
    _staff = widget.staff;
    _isOwner = context.isWorkspaceOwnerOf(widget.workspaceId);
  }

  Future<void> _openEdit() async {
    final result = await context.push<bool>(
      AppRoutes.editStaff,
      extra: {'workspaceId': widget.workspaceId, 'staff': _staff},
    );
    if (result == true && mounted) {
      context.pop(true);
    }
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18, color: DefaultColors.textSecondary),
                const SizedBox(width: 8),
              ],
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.48,
                ),
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: FontSizes.standard,
                    color: DefaultColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  value,
                  textAlign: TextAlign.end,
                  style: const TextStyle(
                    fontSize: FontSizes.standard,
                    fontWeight: FontWeight.w600,
                    color: DefaultColors.textPrimary,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Color _employeeStatusColor(StaffEmploymentStatus status) {
    return switch (status) {
      StaffEmploymentStatus.probation => DefaultColors.warning,
      StaffEmploymentStatus.active => DefaultColors.success,
      StaffEmploymentStatus.onLeave => DefaultColors.disabled,
    };
  }

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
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
          t('staffDetailTitle'),
          style: const TextStyle(
            color: DefaultColors.primary,
            fontSize: FontSizes.medium,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          PermissionGate(
            permission: Perm.staffEdit,
            child: IconButton(
              icon: const Icon(
                Icons.edit_outlined,
                color: DefaultColors.primary,
              ),
              tooltip: t('actionEdit'),
              onPressed: _openEdit,
            ),
          ),
        ],
        bottom: _isOwner
            ? TabBar(
                labelColor: DefaultColors.primary,
                unselectedLabelColor: DefaultColors.textSecondary,
                indicatorColor: DefaultColors.primary,
                tabs: [
                  Tab(text: t('generalInfo')),
                  Tab(text: t('rolesAndPermissions')),
                ],
              )
            : null,
      ),
      body: SafeArea(
        child: _isOwner
            ? TabBarView(
                children: [
                  _buildInfoTab(),
                  StaffRoleTab(
                    workspaceId: widget.workspaceId,
                    staffId: _staff.id,
                    userId: _staff.userId,
                    staffName: _staff.displayName,
                    onAssignPrimaryRole: _openEdit,
                  ),
                ],
              )
            : _buildInfoTab(),
      ),
    );

    if (!_isOwner) return scaffold;
    return DefaultTabController(
      length: 2,
      initialIndex: widget.initialTabIndex,
      child: scaffold,
    );
  }

  Widget _buildInfoTab() {
    final statusColor = _employeeStatusColor(_staff.employeeStatus);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: DefaultColors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: DefaultColors.border),
            ),
            child: Row(
              children: [
                AppAvatar(
                  imageUrl: _staff.avatarUrl,
                  initials: _staff.initials,
                  color: statusColor,
                  size: 56,
                  borderRadius: 16,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _staff.displayName,
                        style: const TextStyle(
                          fontSize: FontSizes.large,
                          fontWeight: FontWeight.bold,
                          color: DefaultColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          if (_staff.staffCode.isNotEmpty)
                            AppBadge(
                              text: _staff.staffCode,
                              color: DefaultColors.primary,
                            ),
                          AppBadge(
                            text: t(_staff.employeeStatusLabelKey),
                            color: statusColor,
                          ),
                          if (!_staff.isActive)
                            AppBadge(
                              text: t('staffAccountLocked'),
                              color: DefaultColors.danger,
                            ),
                          if (!_staff.isEmailVerified)
                            AppBadge(
                              text: t('staffPendingPassword'),
                              color: DefaultColors.warning,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _buildSection(
            title: t('basicInfo'),
            children: [
              _buildInfoRow(
                t('fields.staffCode'),
                _staff.staffCode,
                icon: Icons.badge_outlined,
              ),
              _buildInfoRow(
                t('fields.email'),
                _staff.email,
                icon: Icons.email_outlined,
              ),
              _buildInfoRow(
                t('fields.phoneNumber'),
                _staff.phoneNumber ?? '-',
                icon: Icons.phone_outlined,
              ),
              _buildInfoRow(
                t('fields.gender'),
                t(_staff.genderLabelKey),
                icon: Icons.wc_outlined,
              ),
              _buildInfoRow(
                t('fields.dateOfBirth'),
                _staff.birthday != null
                    ? DateFormat('dd/MM/yyyy').format(_staff.birthday!)
                    : '-',
                icon: Icons.cake_outlined,
              ),
              _buildInfoRow(
                t('fields.joinedAt'),
                _staff.joinedAt != null
                    ? DateFormat('dd/MM/yyyy').format(_staff.joinedAt!)
                    : '-',
                icon: Icons.event_available_outlined,
              ),
            ],
          ),
          if (_staff.notes != null && _staff.notes!.trim().isNotEmpty) ...[
            const SizedBox(height: 16),
            _buildSection(
              title: t('fields.notes'),
              children: [
                Text(
                  _staff.notes!,
                  style: const TextStyle(
                    fontSize: FontSizes.standard,
                    height: 1.5,
                    color: DefaultColors.textPrimary,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          _buildSection(
            title: t('systemInfo'),
            children: [
              _buildInfoRow(
                t('fields.employeeStatus'),
                t(_staff.employeeStatusLabelKey),
                icon: Icons.work_outline_rounded,
              ),
              _buildInfoRow(
                t('fields.accountStatus'),
                _staff.isActive
                    ? t('staffAccountActive')
                    : t('staffAccountLocked'),
                icon: Icons.toggle_on_outlined,
              ),
              _buildInfoRow(
                t('fields.lastLoginAt'),
                _staff.lastLoginAt != null
                    ? FunctionHelper.formatDateTime(_staff.lastLoginAt)
                    : t('staffLastLoginNever'),
                icon: Icons.login_rounded,
              ),
              _buildInfoRow(
                t('createdAtLabel'),
                FunctionHelper.formatDateTime(_staff.createdAt),
                icon: Icons.calendar_today_outlined,
              ),
              _buildInfoRow(
                t('updatedAtLabel'),
                FunctionHelper.formatDateTime(_staff.updatedAt),
                icon: Icons.history_outlined,
              ),
            ],
          ),
          const SizedBox(height: 24),
        ],
      ),
    );
  }
}
