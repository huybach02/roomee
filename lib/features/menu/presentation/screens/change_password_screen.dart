import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/screens/loading_screen.dart';
import 'package:roomee/core/validation/app_validators.dart';
import 'package:roomee/core/widgets/app_banner.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/auth/data/auth_dto.dart';
import 'package:roomee/features/auth/data/auth_repository.dart';

class ChangePasswordScreen extends StatefulWidget {
  final IAuthRepository? authRepository;

  const ChangePasswordScreen({super.key, this.authRepository});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _currentPasswordController =
      TextEditingController();
  final TextEditingController _newPasswordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  late final IAuthRepository _authRepository;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _isLoading = false;
  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  @override
  void initState() {
    super.initState();
    _authRepository = widget.authRepository ?? AuthRepository();
  }

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  String? _validateNewPassword(String? value) {
    final baseError = FieldRules.password()(value);
    if (baseError != null) return baseError;
    if (value == _currentPasswordController.text) {
      return t('validateErrors.newPasswordSameAsCurrent');
    }
    return null;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      setState(() {
        _autovalidateMode = AutovalidateMode.onUserInteraction;
      });
      return;
    }

    setState(() => _isLoading = true);

    try {
      await _authRepository.changePassword(
        ChangePasswordRequest(
          currentPassword: _currentPasswordController.text,
          newPassword: _newPasswordController.text,
        ),
      );

      if (!mounted) return;
      AppNotification.showSuccess(context, t('changePasswordSuccess'));
      context.pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        AppNotification.showError(context, e.message);
      }
    } catch (_) {
      if (mounted) {
        AppNotification.showError(context, t('errors.unexpected'));
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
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
              size: 20,
            ),
            onPressed: () => context.pop(),
          ),
          title: Text(
            t('changePasswordTitle'),
            style: const TextStyle(
              color: DefaultColors.primary,
              fontSize: FontSizes.medium,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            child: Form(
              key: _formKey,
              autovalidateMode: _autovalidateMode,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    t('changePasswordSubtitle'),
                    style: const TextStyle(
                      fontSize: FontSizes.standard,
                      color: DefaultColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),

                  AppTextField(
                    controller: _currentPasswordController,
                    obscureText: _obscureCurrent,
                    textInputAction: TextInputAction.next,
                    labelText: t('fields.currentPassword'),
                    hintText: t('fields.currentPasswordHint'),
                    prefixIcon: const Icon(
                      Icons.lock_outline,
                      color: DefaultColors.textSecondary,
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureCurrent
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        color: DefaultColors.textSecondary,
                      ),
                      onPressed: () {
                        setState(() => _obscureCurrent = !_obscureCurrent);
                      },
                    ),
                    validator: FieldRules.loginPassword(),
                  ),
                  const SizedBox(height: 16),

                  AppTextField(
                    controller: _newPasswordController,
                    obscureText: _obscureNew,
                    textInputAction: TextInputAction.next,
                    labelText: t('fields.newPassword'),
                    hintText: t('fields.passwordHint'),
                    prefixIcon: const Icon(
                      Icons.lock_reset_outlined,
                      color: DefaultColors.textSecondary,
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureNew
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        color: DefaultColors.textSecondary,
                      ),
                      onPressed: () {
                        setState(() => _obscureNew = !_obscureNew);
                      },
                    ),
                    validator: _validateNewPassword,
                  ),
                  const SizedBox(height: 16),

                  AppTextField(
                    controller: _confirmPasswordController,
                    obscureText: _obscureConfirm,
                    textInputAction: TextInputAction.done,
                    labelText: t('fields.confirmPassword'),
                    hintText: t('fields.confirmPasswordHint'),
                    prefixIcon: const Icon(
                      Icons.lock_outline,
                      color: DefaultColors.textSecondary,
                    ),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureConfirm
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        color: DefaultColors.textSecondary,
                      ),
                      onPressed: () {
                        setState(() => _obscureConfirm = !_obscureConfirm);
                      },
                    ),
                    validator: FieldRules.confirmPassword(
                      () => _newPasswordController.text,
                    ),
                  ),
                  const SizedBox(height: 20),

                  AppBanner(
                    type: AppBannerType.info,
                    title: t('changePasswordSessionNoticeTitle'),
                    message: t('changePasswordSessionNoticeDesc'),
                  ),
                  const SizedBox(height: 24),

                  AppButton(
                    text: t('changePasswordButton'),
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
