import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:roomee/core/bloc/active_workspace/active_workspace_cubit.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/permission/permission_extension.dart';
import 'package:roomee/core/screens/loading_screen.dart';
import 'package:roomee/core/validation/app_validators.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_confirm_dialog.dart';
import 'package:roomee/core/widgets/app_date_picker_field.dart';
import 'package:roomee/core/widgets/app_dropdown_field.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/core/widgets/app_segmented_select.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/role/data/models/role_model.dart';
import 'package:roomee/features/role/data/role_repository.dart';
import 'package:roomee/features/staff/presentation/bloc/staff_bloc.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

class StaffFormScreen extends StatefulWidget {
  final String workspaceId;
  final StaffModel? staff;
  final IRoleRepository? roleRepository;

  const StaffFormScreen({
    super.key,
    required this.workspaceId,
    this.staff,
    this.roleRepository,
  });

  bool get isEditMode => staff != null;

  @override
  State<StaffFormScreen> createState() => _StaffFormScreenState();
}

class _StaffFormScreenState extends State<StaffFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _staffCodeController;
  late final TextEditingController _emailController;
  late final TextEditingController _fullNameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _notesController;

  late Gender _selectedGender;
  late StaffEmploymentStatus _employeeStatus;
  late bool _isActive;
  late DateTime _joinedAt;
  DateTime? _birthday;
  bool _isLoading = false;
  bool _emailManuallyEdited = false;
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  /// Chỉ chủ trọ được chọn / đổi vai trò chính.
  late final bool _isOwner;

  /// `''` = không có vai trò chính.
  late String _primaryRoleId;
  List<RoleModel> _roles = const [];
  bool _isLoadingRoles = false;

  @override
  void initState() {
    super.initState();
    final staff = widget.staff;
    _staffCodeController = TextEditingController(text: staff?.staffCode ?? '');
    _emailController = TextEditingController(text: staff?.email ?? '');
    _fullNameController = TextEditingController(text: staff?.fullName ?? '');
    _phoneController = TextEditingController(text: staff?.phoneNumber ?? '');
    _notesController = TextEditingController(text: staff?.notes ?? '');
    _selectedGender = staff?.gender ?? Gender.male;
    _employeeStatus = staff?.employeeStatus ?? StaffEmploymentStatus.active;
    _isActive = staff?.isActive ?? true;
    _joinedAt = staff?.joinedAt ?? DateTime.now();
    _birthday = staff?.birthday;
    _primaryRoleId = staff?.primaryRoleId ?? '';
    _isOwner = context.isWorkspaceOwnerOf(widget.workspaceId);
    if (_isOwner) _loadRoles();
  }

  Future<void> _loadRoles() async {
    setState(() => _isLoadingRoles = true);
    try {
      final result = await (widget.roleRepository ?? RoleRepository()).getRoles(
        widget.workspaceId,
        queryParameters: {'all': true},
      );
      if (mounted) setState(() => _roles = result.data);
    } on ApiException catch (e) {
      if (mounted) AppNotification.showError(context, e.message);
    } finally {
      if (mounted) setState(() => _isLoadingRoles = false);
    }
  }

  @override
  void dispose() {
    _staffCodeController.dispose();
    _emailController.dispose();
    _fullNameController.dispose();
    _phoneController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _onFullNameChanged(String value) {
    if (widget.isEditMode || _emailManuallyEdited) return;
    _emailController.text = _buildSuggestedEmail(value);
  }

  String _resolveWorkspaceCode() {
    try {
      return context
              .read<ActiveWorkspaceCubit>()
              .state
              .findById(widget.workspaceId)
              ?.code ??
          '';
    } on ProviderNotFoundException {
      return '';
    }
  }

  String _buildSuggestedEmail(String fullName) {
    final localName = FunctionHelper.stripDiacritics(fullName)
        .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')
        .toLowerCase();
    if (localName.isEmpty) return '';

    final prefix = _resolveWorkspaceCode().trim().toLowerCase();
    return prefix.isEmpty
        ? '$localName@gmail.com'
        : '$prefix.$localName@gmail.com';
  }

  Future<void> _submitForm() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      setState(() {
        _autovalidateMode = AutovalidateMode.onUserInteraction;
      });
      return;
    }

    final fullName = _fullNameController.text.trim();
    final phone = _phoneController.text.trim();
    final notes = _notesController.text.trim();

    final data = <String, dynamic>{
      'fullName': fullName,
      'phoneNumber': phone.isEmpty ? null : phone,
      'gender': _selectedGender.name,
      'birthday': _birthday != null
          ? DateFormat('yyyy-MM-dd').format(_birthday!)
          : null,
      'joinedAt': DateFormat('yyyy-MM-dd').format(_joinedAt),
      'employeeStatus': _employeeStatus.value,
      'notes': notes.isEmpty ? null : notes,
    };

    if (_isOwner) {
      final roleId = _primaryRoleId.isEmpty ? null : _primaryRoleId;
      final previousRoleId = widget.staff?.primaryRoleId;
      if (!widget.isEditMode) {
        if (roleId != null) data['roleId'] = roleId;
      } else if (roleId != previousRoleId) {
        if (previousRoleId != null) {
          final confirmed = await AppConfirmDialog.show(
            context,
            title: t('changePrimaryRoleTitle'),
            message: t('changePrimaryRoleWarning'),
          );
          if (confirmed != true || !mounted) return;
        }
        data['roleId'] = roleId;
      }
    }

    if (widget.isEditMode) {
      data['isActive'] = _isActive;
      context.read<StaffBloc>().add(
        StaffUpdateEvent(
          workspaceId: widget.workspaceId,
          id: widget.staff!.id,
          data: data,
        ),
      );
    } else {
      data['email'] = _emailController.text.trim().toLowerCase();
      context.read<StaffBloc>().add(
        StaffCreateEvent(workspaceId: widget.workspaceId, data: data),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isEditMode
        ? t('staffEditTitle')
        : t('staffCreateTitle');
    final subtitle = widget.isEditMode
        ? t('staffEditSubtitle')
        : t('staffCreateSubtitle');
    final buttonText = widget.isEditMode
        ? t('common.saveChanges')
        : t('common.createButton');

    return BlocConsumer<StaffBloc, StaffState>(
      listener: (context, state) {
        setState(() {
          _isLoading = state is StaffLoading;
        });

        if (state is StaffCreateSuccess &&
            state.workspaceId == widget.workspaceId) {
          AppNotification.showSuccess(context, t('staffCreateSuccess'));
          context.pop(true);
        } else if (state is StaffUpdateSuccess &&
            state.workspaceId == widget.workspaceId) {
          AppNotification.showSuccess(context, t('staffUpdateSuccess'));
          context.pop(true);
        } else if (state is StaffFailure) {
          AppNotification.showError(context, state.message);
        }
      },
      builder: (context, state) {
        return LoadingOverlay(
          isLoading: _isLoading,
          child: Scaffold(
            backgroundColor: DefaultColors.white,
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
                title,
                style: const TextStyle(
                  color: DefaultColors.primary,
                  fontSize: FontSizes.medium,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24.0,
                  vertical: 16.0,
                ),
                child: Form(
                  key: _formKey,
                  autovalidateMode: _autovalidateMode,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        subtitle,
                        style: const TextStyle(
                          fontSize: FontSizes.standard,
                          color: DefaultColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 24),
                      AppTextField(
                        controller: _fullNameController,
                        textInputAction: TextInputAction.next,
                        labelText: t('fields.fullName'),
                        hintText: t('fields.fullNameHint'),
                        prefixIcon: const Icon(
                          Icons.person_outline_rounded,
                          color: DefaultColors.textSecondary,
                        ),
                        onChanged: _onFullNameChanged,
                        validator: FieldRules.fullName(),
                      ),
                      const SizedBox(height: 20),
                      AppTextField(
                        controller: _emailController,
                        enabled: !widget.isEditMode,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        labelText: t('fields.email'),
                        hintText: t('fields.emailHint'),
                        helperText: widget.isEditMode
                            ? null
                            : t('fields.emailSuggestionHint'),
                        prefixIcon: const Icon(
                          Icons.email_outlined,
                          color: DefaultColors.textSecondary,
                        ),
                        onChanged: (value) {
                          _emailManuallyEdited = value.trim().isNotEmpty;
                        },
                        validator: widget.isEditMode
                            ? null
                            : FieldRules.email(),
                      ),
                      const SizedBox(height: 20),
                      if (widget.isEditMode) ...[
                        AppTextField(
                          controller: _staffCodeController,
                          enabled: false,
                          labelText: t('fields.staffCode'),
                          hintText: t('fields.staffCodeHint'),
                          prefixIcon: const Icon(
                            Icons.badge_outlined,
                            color: DefaultColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                      AppTextField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.next,
                        labelText: t('fields.phoneNumber'),
                        hintText: t('fields.phoneNumberHint'),
                        prefixIcon: const Icon(
                          Icons.phone_outlined,
                          color: DefaultColors.textSecondary,
                        ),
                        validator: FieldRules.phone(),
                      ),
                      const SizedBox(height: 20),
                      AppDatePickerField(
                        selectedDate: _joinedAt,
                        initialDate: _joinedAt,
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now().add(const Duration(days: 365)),
                        labelText: t('fields.joinedAt'),
                        hintText: t('fields.joinedAtHint'),
                        onDateSelected: (date) {
                          setState(() {
                            _joinedAt = date;
                          });
                        },
                      ),
                      const SizedBox(height: 20),
                      AppDropdownField<StaffEmploymentStatus>(
                        value: _employeeStatus,
                        options: StaffEmploymentStatus.values
                            .map(
                              (status) => AppDropdownOption(
                                value: status,
                                label: t(status.labelKey),
                              ),
                            )
                            .toList(),
                        labelText: t('fields.employeeStatus'),
                        hintText: t('fields.employeeStatus'),
                        prefixIcon: const Icon(
                          Icons.work_outline_rounded,
                          color: DefaultColors.textSecondary,
                        ),
                        onChanged: (status) {
                          setState(() {
                            _employeeStatus = status;
                          });
                        },
                      ),
                      if (_isOwner) ...[
                        const SizedBox(height: 20),
                        AppDropdownField<String>(
                          value: _primaryRoleId,
                          isLoading: _isLoadingRoles,
                          initialLabel: widget.staff?.primaryRoleName,
                          options: [
                            AppDropdownOption(value: '', label: t('noRole')),
                            ..._roles.map(
                              (role) => AppDropdownOption(
                                value: role.id,
                                label: role.name,
                                enabled: role.isActive,
                                trailing: role.isActive
                                    ? null
                                    : AppBadge(
                                        text: t('roleStatusInactive'),
                                        color: DefaultColors.textSecondary,
                                      ),
                              ),
                            ),
                          ],
                          labelText: t('primaryRole'),
                          hintText: t('noRole'),
                          searchHint: t('roleSearchHint'),
                          prefixIcon: const Icon(
                            Icons.admin_panel_settings_outlined,
                            color: DefaultColors.textSecondary,
                          ),
                          onChanged: (roleId) {
                            setState(() {
                              _primaryRoleId = roleId;
                            });
                          },
                        ),
                      ],
                      const SizedBox(height: 20),
                      AppDropdownField<Gender>(
                        value: _selectedGender,
                        options: [
                          AppDropdownOption(
                            value: Gender.male,
                            label: t('genderMale'),
                          ),
                          AppDropdownOption(
                            value: Gender.female,
                            label: t('genderFemale'),
                          ),
                          AppDropdownOption(
                            value: Gender.other,
                            label: t('genderOther'),
                          ),
                        ],
                        labelText: t('fields.gender'),
                        hintText: t('fields.gender'),
                        prefixIcon: const Icon(
                          Icons.wc_outlined,
                          color: DefaultColors.textSecondary,
                        ),
                        onChanged: (gender) {
                          setState(() {
                            _selectedGender = gender;
                          });
                        },
                      ),
                      const SizedBox(height: 20),
                      AppDatePickerField(
                        selectedDate: _birthday,
                        initialDate: _birthday,
                        firstDate: DateTime(1900),
                        lastDate: DateTime.now(),
                        labelText: t('fields.dateOfBirth'),
                        hintText: t('fields.dateOfBirthHint'),
                        onDateSelected: (date) {
                          setState(() {
                            _birthday = date;
                          });
                        },
                      ),
                      const SizedBox(height: 20),
                      AppTextField(
                        controller: _notesController,
                        maxLines: 3,
                        textInputAction: TextInputAction.newline,
                        labelText: t('fields.notes'),
                        hintText: t('fields.notesHint'),
                        prefixIcon: const Icon(
                          Icons.notes_outlined,
                          color: DefaultColors.textSecondary,
                        ),
                      ),
                      if (widget.isEditMode) ...[
                        const SizedBox(height: 20),
                        AppSegmentedSelect<bool>(
                          selected: _isActive,
                          labelText: t('fields.accountStatus'),
                          options: [
                            AppSelectOption(
                              value: true,
                              label: t('staffAccountActive'),
                            ),
                            AppSelectOption(
                              value: false,
                              label: t('staffAccountLocked'),
                            ),
                          ],
                          onChanged: (value) {
                            setState(() {
                              _isActive = value;
                            });
                          },
                        ),
                      ],
                      const SizedBox(height: 32),
                      AppButton(
                        text: buttonText,
                        type: AppButtonType.primary,
                        onPressed: _submitForm,
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
