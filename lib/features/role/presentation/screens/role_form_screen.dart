import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/screens/loading_screen.dart';
import 'package:roomee/core/validation/app_validators.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/role/data/models/role_model.dart';
import 'package:roomee/features/role/presentation/bloc/permission_catalog_cubit.dart';
import 'package:roomee/features/role/presentation/bloc/role_bloc.dart';
import 'package:roomee/features/role/presentation/widgets/permission_matrix.dart';

/// Form tạo / sửa vai trò. Cần `RoleBloc` và `PermissionCatalogCubit` (đã `load()`) phía trên.
class RoleFormScreen extends StatefulWidget {
  final String workspaceId;
  final RoleModel? role;

  const RoleFormScreen({super.key, required this.workspaceId, this.role});

  bool get isEditMode => role != null;

  @override
  State<RoleFormScreen> createState() => _RoleFormScreenState();
}

class _RoleFormScreenState extends State<RoleFormScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;
  late RolePermissions _permissions;
  bool _isLoading = false;
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  @override
  void initState() {
    super.initState();
    final role = widget.role;
    _nameController = TextEditingController(text: role?.name ?? '');
    _descriptionController = TextEditingController(
      text: role?.description ?? '',
    );
    _permissions = {
      for (final entry in (role?.permissions ?? const {}).entries)
        entry.key: Map<String, bool>.from(entry.value),
    };
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _submitForm() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      setState(() {
        _autovalidateMode = AutovalidateMode.onUserInteraction;
      });
      return;
    }

    final description = _descriptionController.text.trim();
    final data = <String, dynamic>{
      'name': _nameController.text.trim(),
      'description': description.isEmpty ? null : description,
      'permissions': _permissions,
    };

    final bloc = context.read<RoleBloc>();
    if (widget.isEditMode) {
      bloc.add(
        RoleUpdateEvent(
          workspaceId: widget.workspaceId,
          id: widget.role!.id,
          data: data,
        ),
      );
    } else {
      bloc.add(RoleCreateEvent(workspaceId: widget.workspaceId, data: data));
    }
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
          value: _permissions,
          onChanged: (value) => setState(() => _permissions = value),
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

        if (state is RoleCreateSuccess &&
            state.workspaceId == widget.workspaceId) {
          AppNotification.showSuccess(context, t('roleCreateSuccess'));
          context.pop(true);
        } else if (state is RoleUpdateSuccess &&
            state.workspaceId == widget.workspaceId) {
          AppNotification.showSuccess(context, t('roleUpdateSuccess'));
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
              widget.isEditMode ? t('editRole') : t('createRole'),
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
                horizontal: 16.0,
                vertical: 16.0,
              ),
              child: Form(
                key: _formKey,
                autovalidateMode: _autovalidateMode,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      t('roleCreateSubtitle'),
                      style: const TextStyle(
                        fontSize: FontSizes.standard,
                        color: DefaultColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 20),
                    AppTextField(
                      controller: _nameController,
                      textInputAction: TextInputAction.next,
                      labelText: t('fields.roleName'),
                      hintText: t('fields.roleNameHint'),
                      prefixIcon: const Icon(
                        Icons.admin_panel_settings_outlined,
                        color: DefaultColors.textSecondary,
                      ),
                      validator: FieldRules.roleName(),
                    ),
                    const SizedBox(height: 20),
                    AppTextField(
                      controller: _descriptionController,
                      maxLines: 3,
                      textInputAction: TextInputAction.newline,
                      labelText: t('fields.roleDescription'),
                      hintText: t('fields.roleDescriptionHint'),
                      prefixIcon: const Icon(
                        Icons.notes_outlined,
                        color: DefaultColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 24),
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
                    const SizedBox(height: 32),
                    AppButton(
                      text: widget.isEditMode
                          ? t('common.saveChanges')
                          : t('common.createButton'),
                      onPressed: _submitForm,
                    ),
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
