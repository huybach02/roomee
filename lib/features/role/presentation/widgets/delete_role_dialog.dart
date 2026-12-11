import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_confirm_dialog.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/features/role/data/models/role_model.dart';
import 'package:roomee/features/role/presentation/bloc/role_bloc.dart';
import 'package:roomee/utils/function_helper.dart';

/// Dialog cảnh báo xoá hoặc tạm dừng vai trò còn người giữ (nhóm chính / tạm, tick xác nhận).
/// Kèm các helper luồng xoá & đổi trạng thái dùng chung cho danh sách và chi tiết vai trò.
class DeleteRoleDialog extends StatefulWidget {
  static const int maxPeoplePerGroup = 5;

  final String roleName;
  final String workspaceId;
  final RoleHoldersModel holders;
  final bool isDeactivate;

  const DeleteRoleDialog({
    super.key,
    required this.roleName,
    required this.workspaceId,
    required this.holders,
    this.isDeactivate = false,
  });

  static void request(
    BuildContext context, {
    required String workspaceId,
    required RoleModel role,
  }) {
    final bloc = context.read<RoleBloc>();
    final event = RoleDeleteEvent(workspaceId: workspaceId, id: role.id);
    if (role.assignmentCount > 0) {
      bloc.add(event);
      return;
    }
    AppConfirmDialog.show(
      context,
      title: t('deleteConfirmTitle'),
      message: t('deleteRoleConfirm', {'name': role.name}),
      confirmText: t('actionDelete'),
      isDanger: true,
      onConfirm: () => bloc.add(event),
    );
  }

  static void requestToggleStatus(
    BuildContext context, {
    required String workspaceId,
    required RoleModel role,
    required bool isActive,
  }) {
    final bloc = context.read<RoleBloc>();
    final event = RoleToggleStatusEvent(
      workspaceId: workspaceId,
      id: role.id,
      isActive: isActive,
    );
    if (isActive || role.assignmentCount > 0) {
      bloc.add(event);
      return;
    }
    AppConfirmDialog.show(
      context,
      title: t('deactivateRoleConfirmTitle'),
      message: t('deactivateRoleConfirm', {'name': role.name}),
      confirmText: t('actionDeactivate'),
      isDanger: true,
      onConfirm: () => bloc.add(event),
    );
  }

  static Future<void> confirmForce(
    BuildContext context, {
    required RoleDeleteInUse state,
    required String roleName,
  }) async {
    final bloc = context.read<RoleBloc>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => DeleteRoleDialog(
        roleName: roleName,
        workspaceId: state.workspaceId,
        holders: state.holders,
      ),
    );
    if (confirmed == true) {
      bloc.add(
        RoleDeleteEvent(
          workspaceId: state.workspaceId,
          id: state.id,
          force: true,
        ),
      );
    }
  }

  static Future<void> confirmForceDeactivate(
    BuildContext context, {
    required RoleDeactivateInUse state,
    required String roleName,
  }) async {
    final bloc = context.read<RoleBloc>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => DeleteRoleDialog(
        roleName: roleName,
        workspaceId: state.workspaceId,
        holders: state.holders,
        isDeactivate: true,
      ),
    );
    if (confirmed == true) {
      bloc.add(
        RoleToggleStatusEvent(
          workspaceId: state.workspaceId,
          id: state.id,
          isActive: false,
          force: true,
        ),
      );
    }
  }

  static void showResult(
    BuildContext context,
    RoleDeleteResultModel result, {
    VoidCallback? onViewStaffs,
  }) {
    if (result.primaryRevokedCount > 0) {
      AppNotification.showWarning(
        context,
        t('roleDeletedNoPrimary', {'count': '${result.primaryRevokedCount}'}),
        action: onViewStaffs == null
            ? null
            : SnackBarAction(
                label: t('viewStaffs'),
                textColor: DefaultColors.white,
                onPressed: onViewStaffs,
              ),
      );
    } else {
      AppNotification.showSuccess(context, t('roleDeleteSuccess'));
    }
  }

  @override
  State<DeleteRoleDialog> createState() => _DeleteRoleDialogState();
}

class _DeleteRoleDialogState extends State<DeleteRoleDialog> {
  bool _acknowledged = false;

  static const TextStyle _bodyStyle = TextStyle(
    fontSize: FontSizes.standard,
    color: DefaultColors.textSecondary,
  );

  String _holderLabel(RoleHolderBriefModel holder) {
    final home = holder.homeWorkspaceName;
    final fromOtherWorkspace =
        home != null && holder.homeWorkspaceId != widget.workspaceId;
    return fromOtherWorkspace
        ? '${holder.displayName} ($home)'
        : holder.displayName;
  }

  Widget _buildGroup(String title, List<RoleHolderBriefModel> people) {
    final shown = people.take(DeleteRoleDialog.maxPeoplePerGroup).toList();
    final remaining = people.length - shown.length;

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$title (${people.length})',
            style: const TextStyle(
              fontSize: FontSizes.standard,
              fontWeight: FontWeight.bold,
              color: DefaultColors.textPrimary,
            ),
          ),
          for (final holder in shown)
            Padding(
              padding: const EdgeInsets.only(left: 8, top: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('• ${_holderLabel(holder)}', style: _bodyStyle),
                  if (holder.startsAt != null || holder.expiresAt != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Text(
                        '${FunctionHelper.formatDate(holder.startsAt, pattern: 'dd/MM')}'
                        ' → '
                        '${FunctionHelper.formatDate(holder.expiresAt, pattern: 'dd/MM')}',
                        style: const TextStyle(
                          fontSize: FontSizes.small,
                          color: DefaultColors.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (remaining > 0)
            Padding(
              padding: const EdgeInsets.only(left: 8, top: 4),
              child: Text(
                t('andMorePeople', {'count': '$remaining'}),
                style: _bodyStyle.copyWith(fontStyle: FontStyle.italic),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 8, top: 4),
      child: Text('• $text', style: _bodyStyle),
    );
  }

  @override
  Widget build(BuildContext context) {
    final holders = widget.holders;
    final isDeactivate = widget.isDeactivate;

    return AlertDialog(
      backgroundColor: DefaultColors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          const Icon(Icons.warning_amber_rounded, color: DefaultColors.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              t(
                isDeactivate
                    ? 'deactivateRoleInUseTitle'
                    : 'deleteRoleInUseTitle',
                {'name': widget.roleName},
              ),
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: DefaultColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              t(
                isDeactivate
                    ? 'deactivateRoleInUseDesc'
                    : 'deleteRoleInUseDesc',
                {'count': '${holders.total}'},
              ),
              style: _bodyStyle,
            ),
            if (holders.primary.isNotEmpty)
              _buildGroup(t('primaryRole'), holders.primary),
            if (holders.temporary.isNotEmpty)
              _buildGroup(t('temporaryRoles'), holders.temporary),
            const SizedBox(height: 16),
            Text(
              t(isDeactivate ? 'deactivateRoleAfter' : 'deleteRoleAfter'),
              style: const TextStyle(
                fontSize: FontSizes.standard,
                fontWeight: FontWeight.bold,
                color: DefaultColors.textPrimary,
              ),
            ),
            if (isDeactivate) ...[
              _buildBullet(t('deactivateRoleLosePermissions')),
              _buildBullet(t('deactivateRoleKeepAssignments')),
            ] else ...[
              if (holders.primary.isNotEmpty)
                _buildBullet(
                  t('deleteRoleLosePrimary', {
                    'count': '${holders.primary.length}',
                  }),
                ),
              if (holders.temporary.isNotEmpty)
                _buildBullet(t('deleteRoleRevokeTemporary')),
              _buildBullet(t('deleteRoleLoseCustom')),
              _buildBullet(t('cannotUndo')),
            ],
            const SizedBox(height: 8),
            CheckboxListTile(
              value: _acknowledged,
              onChanged: (value) =>
                  setState(() => _acknowledged = value ?? false),
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: DefaultColors.danger,
              title: Text(
                t(
                  isDeactivate
                      ? 'deactivateRoleAcknowledge'
                      : 'deleteRoleAcknowledge',
                ),
                style: const TextStyle(
                  fontSize: FontSizes.standard,
                  fontWeight: FontWeight.w600,
                  color: DefaultColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            t('cancel'),
            style: const TextStyle(
              color: DefaultColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        ElevatedButton(
          onPressed: _acknowledged
              ? () => Navigator.of(context).pop(true)
              : null,
          style: ElevatedButton.styleFrom(
            backgroundColor: DefaultColors.danger,
          ),
          child: Text(
            t(isDeactivate ? 'actionDeactivate' : 'deleteRole'),
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: DefaultColors.white,
            ),
          ),
        ),
      ],
    );
  }
}
