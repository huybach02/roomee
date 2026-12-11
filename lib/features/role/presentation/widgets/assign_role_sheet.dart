import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/screens/loading_screen.dart';
import 'package:roomee/core/validation/app_validators.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_date_picker_field.dart';
import 'package:roomee/core/widgets/app_dropdown_field.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/role/data/models/permission_catalog_model.dart';
import 'package:roomee/features/role/data/models/role_assignment_model.dart';
import 'package:roomee/features/role/data/models/role_model.dart';
import 'package:roomee/features/role/data/role_assignment_repository.dart';
import 'package:roomee/features/role/data/role_repository.dart';
import 'package:roomee/features/role/presentation/widgets/permission_matrix.dart';

/// Bottom sheet gán vai trò tạm cho 1 nhân sự (cố định), hoặc sửa thời hạn
/// khi truyền [assignment] (khoá Workspace + Vai trò). Lưu xong `pop(true)`.
class AssignRoleSheet extends StatefulWidget {
  final String userId;
  final String staffName;

  /// Workspace của chủ trọ được chọn để gán.
  final List<WorkspaceBriefModel> workspaces;
  final String initialWorkspaceId;

  /// Vai trò nhân sự đang giữ → ẩn khỏi danh sách chọn.
  final Set<String> heldRoleIds;
  final List<PermissionCatalogModel> catalog;
  final RoleAssignmentModel? assignment;
  final IRoleAssignmentRepository? repository;
  final IRoleRepository? roleRepository;

  const AssignRoleSheet({
    super.key,
    required this.userId,
    required this.staffName,
    required this.workspaces,
    required this.initialWorkspaceId,
    required this.heldRoleIds,
    required this.catalog,
    this.assignment,
    this.repository,
    this.roleRepository,
  });

  bool get isEditMode => assignment != null;

  static Future<bool?> show(BuildContext context, AssignRoleSheet sheet) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: DefaultColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => sheet,
    );
  }

  @override
  State<AssignRoleSheet> createState() => _AssignRoleSheetState();
}

class _AssignRoleSheetState extends State<AssignRoleSheet> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _noteController;
  late final IRoleAssignmentRepository _repository;

  late String _workspaceId;
  String? _roleId;
  List<RoleModel> _roles = const [];
  bool _isLoadingRoles = false;

  late DateTime _startDate;
  DateTime? _endDate;

  /// Vai trò đã hiệu lực thì không đổi "Từ ngày".
  late final bool _isStartLocked;
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? RoleAssignmentRepository();
    final assignment = widget.assignment;
    _noteController = TextEditingController(text: assignment?.note ?? '');
    _workspaceId = assignment?.workspace.id ?? widget.initialWorkspaceId;
    _roleId = assignment?.roleId;
    _startDate = _dateOnly(assignment?.startsAt?.toLocal() ?? DateTime.now());
    _endDate = assignment?.expiresAt != null
        ? _dateOnly(assignment!.expiresAt!.toLocal())
        : null;
    _isStartLocked = assignment != null && assignment.status != 'upcoming';
    if (!widget.isEditMode) _loadRoles();
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _loadRoles() async {
    setState(() => _isLoadingRoles = true);
    try {
      final result = await (widget.roleRepository ?? RoleRepository()).getRoles(
        _workspaceId,
        queryParameters: {'all': true},
      );
      if (mounted) setState(() => _roles = result.data);
    } on ApiException catch (e) {
      if (mounted) AppNotification.showError(context, e.message);
    } finally {
      if (mounted) setState(() => _isLoadingRoles = false);
    }
  }

  void _onWorkspaceChanged(String workspaceId) {
    if (workspaceId == _workspaceId) return;
    setState(() {
      _workspaceId = workspaceId;
      _roleId = null;
      _roles = const [];
    });
    _loadRoles();
  }

  RolePermissions? get _selectedRolePermissions {
    if (widget.isEditMode) return widget.assignment!.rolePermissions;
    return _roles.where((r) => r.id == _roleId).firstOrNull?.permissions;
  }

  /// "Đến ngày": bắt buộc và không trước "Từ ngày".
  String? _validateEndDate(String? value) {
    final required = Validators.required()(value);
    if (required != null) return required;
    if (_endDate != null && _endDate!.isBefore(_startDate)) {
      return t('validateErrors.invalidPeriod');
    }
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      setState(() => _autovalidateMode = AutovalidateMode.onUserInteraction);
      return;
    }

    // Đơn vị là cả ngày: 00:00:00 → 23:59:59 theo giờ thiết bị.
    final startsAt = _startDate;
    final end = _endDate!;
    final expiresAt = DateTime(end.year, end.month, end.day, 23, 59, 59);
    final note = _noteController.text.trim();

    LoadingScreen.show(context);
    try {
      if (widget.isEditMode) {
        final assignment = widget.assignment!;
        await _repository.updatePeriod(
          assignment.workspace.id,
          assignment.id,
          startsAt: _isStartLocked ? null : startsAt,
          expiresAt: expiresAt,
          note: note.isEmpty ? null : note,
        );
      } else {
        await _repository.assignTemporary(
          _workspaceId,
          userId: widget.userId,
          roleId: _roleId!,
          startsAt: startsAt,
          expiresAt: expiresAt,
          note: note.isEmpty ? null : note,
        );
      }
      if (!mounted) return;
      LoadingScreen.hide(context);
      AppNotification.showSuccess(
        context,
        t(
          widget.isEditMode
              ? 'roleAssignmentPeriodUpdateSuccess'
              : 'roleAssignmentCreateSuccess',
        ),
      );
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      LoadingScreen.hide(context);
      AppNotification.showError(context, e.message);
    }
  }

  Widget _buildRolePreview(RolePermissions permissions) {
    final total = widget.catalog.fold<int>(
      0,
      (sum, m) => sum + m.actions.length,
    );
    final granted = widget.catalog.fold<int>(
      0,
      (sum, m) =>
          sum +
          m.actions.where((a) => permissions[m.module]?[a.key] == true).length,
    );
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: EdgeInsets.zero,
        title: Text(
          '${t('viewRolePermissions')} '
          '(${t('permissionCount', {'granted': '$granted', 'total': '$total'})})',
          style: const TextStyle(
            fontSize: FontSizes.standard,
            fontWeight: FontWeight.w600,
            color: DefaultColors.primary,
          ),
        ),
        children: [
          PermissionMatrix(
            catalog: widget.catalog,
            value: permissions,
            readOnly: true,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final assignment = widget.assignment;
    final today = _dateOnly(DateTime.now());
    final roleOptions = _roles
        .where((r) => !widget.heldRoleIds.contains(r.id))
        .map(
          (r) => AppDropdownOption<String>(
            value: r.id,
            label: r.name,
            enabled: r.isActive,
            trailing: r.isActive
                ? null
                : AppBadge(
                    text: t('roleStatusInactive'),
                    color: DefaultColors.textSecondary,
                  ),
          ),
        )
        .toList();
    final rolePermissions = _selectedRolePermissions;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
          child: Form(
            key: _formKey,
            autovalidateMode: _autovalidateMode,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.isEditMode
                      ? t('editPeriod')
                      : t('assignTemporaryRoleFor', {'name': widget.staffName}),
                  style: const TextStyle(
                    fontSize: FontSizes.medium,
                    fontWeight: FontWeight.bold,
                    color: DefaultColors.primary,
                  ),
                ),
                const SizedBox(height: 20),
                AppDropdownField<String>(
                  labelText: t('fields.workspace'),
                  value: _workspaceId,
                  enabled: !widget.isEditMode,
                  initialLabel: assignment?.workspace.name,
                  options: [
                    for (final ws in widget.workspaces)
                      AppDropdownOption(value: ws.id, label: ws.name),
                  ],
                  onChanged: _onWorkspaceChanged,
                  validator: Validators.required(),
                ),
                const SizedBox(height: 16),
                AppDropdownField<String>(
                  labelText: t('fields.role'),
                  hintText: t('fields.roleSelectHint'),
                  searchHint: t('roleSearchHint'),
                  emptyText: t('roleEmptyTitle'),
                  value: _roleId,
                  enabled: !widget.isEditMode,
                  isLoading: _isLoadingRoles,
                  initialLabel: assignment?.roleName,
                  options: roleOptions,
                  onChanged: (value) => setState(() => _roleId = value),
                  validator: Validators.required(),
                ),
                const SizedBox(height: 16),
                AppDatePickerField(
                  labelText: t('fields.startsAt'),
                  selectedDate: _startDate,
                  firstDate: _startDate.isBefore(today) ? _startDate : today,
                  enabled: !_isStartLocked,
                  onDateSelected: (date) => setState(() => _startDate = date),
                  validator: Validators.required(),
                ),
                const SizedBox(height: 16),
                AppDatePickerField(
                  labelText: t('fields.expiresAt'),
                  selectedDate: _endDate,
                  firstDate: today,
                  onDateSelected: (date) => setState(() => _endDate = date),
                  validator: _validateEndDate,
                ),
                const SizedBox(height: 6),
                Text(
                  t('fields.expiresAtHint'),
                  style: const TextStyle(
                    fontSize: FontSizes.small,
                    color: DefaultColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _noteController,
                  labelText: t('fields.assignmentNote'),
                  hintText: t('fields.assignmentNoteHint'),
                  maxLines: 2,
                ),
                if (rolePermissions != null) ...[
                  const SizedBox(height: 8),
                  _buildRolePreview(rolePermissions),
                ],
                const SizedBox(height: 20),
                AppButton(
                  text: widget.isEditMode
                      ? t('common.saveChanges')
                      : t('assignRole'),
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
