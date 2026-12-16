import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_image_picker.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  String _roleLabel(UserRole role) => switch (role) {
        UserRole.landlord => t('roleLandlord'),
        UserRole.staff => t('roleStaff'),
        UserRole.tenant => t('roleTenant'),
        UserRole.admin => t('roleAdmin'),
      };

  Color _roleColor(UserRole role) => switch (role) {
        UserRole.landlord => DefaultColors.primary,
        UserRole.staff => DefaultColors.info,
        UserRole.tenant => DefaultColors.secondary,
        UserRole.admin => DefaultColors.warning,
      };

  String _genderLabel(Gender gender) => switch (gender) {
        Gender.male => t('genderMale'),
        Gender.female => t('genderFemale'),
        Gender.other => t('genderOther'),
      };

  Widget _buildSection({
    required String title,
    required List<Widget> children,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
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
          const Divider(height: 1, color: DefaultColors.divider),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    String label,
    String? value, {
    required IconData icon,
  }) {
    final trimmed = value?.trim();
    final hasValue = trimmed != null && trimmed.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: DefaultColors.textSecondary),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: constraints.maxWidth * 0.44,
                ),
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: FontSizes.standard,
                    color: DefaultColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  hasValue ? trimmed : t('notUpdated'),
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: FontSizes.standard,
                    fontWeight: hasValue ? FontWeight.w600 : FontWeight.normal,
                    color: hasValue
                        ? DefaultColors.textPrimary
                        : DefaultColors.textHint,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DefaultColors.background,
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
          t('profileTitle'),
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
            tooltip: t('profileEditTitle'),
            onPressed: () => context.push(AppRoutes.editProfile),
          ),
        ],
      ),
      body: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, state) {
          final user = state is Authenticated ? state.user : null;
          if (user == null) {
            return const SizedBox.shrink();
          }

          final hasAvatar =
              user.avatarUrl != null && user.avatarUrl!.trim().isNotEmpty;

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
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
                    child: Column(
                      children: [
                        GestureDetector(
                          onTap: hasAvatar
                              ? () => AppImagePicker.showImagePreview(
                                    context,
                                    imageUrl: user.avatarUrl,
                                  )
                              : null,
                          child: AppAvatar(
                            imageUrl: user.avatarUrl,
                            initials: user.initials,
                            fallbackIcon: Icons.person_outline_rounded,
                            color: DefaultColors.primary,
                            size: 80,
                            isCircle: true,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          user.displayName,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: FontSizes.medium,
                            fontWeight: FontWeight.bold,
                            color: DefaultColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          user.email,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: FontSizes.standard,
                            color: DefaultColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        AppBadge(
                          text: _roleLabel(user.role),
                          color: _roleColor(user.role),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  _buildSection(
                    title: t('profilePersonalInfo'),
                    children: [
                      _buildInfoRow(
                        t('fields.fullName'),
                        user.fullName,
                        icon: Icons.badge_outlined,
                      ),
                      _buildInfoRow(
                        t('fields.email'),
                        user.email,
                        icon: Icons.email_outlined,
                      ),
                      _buildInfoRow(
                        t('fields.phoneNumber'),
                        user.phoneNumber,
                        icon: Icons.phone_outlined,
                      ),
                      _buildInfoRow(
                        t('fields.gender'),
                        _genderLabel(user.gender),
                        icon: Icons.wc_outlined,
                      ),
                      _buildInfoRow(
                        t('fields.dateOfBirth'),
                        user.birthday != null
                            ? FunctionHelper.formatDate(user.birthday)
                            : null,
                        icon: Icons.cake_outlined,
                      ),
                      _buildInfoRow(
                        t('fields.province'),
                        user.province?.fullName,
                        icon: Icons.location_city_outlined,
                      ),
                      _buildInfoRow(
                        t('fields.ward'),
                        user.ward?.fullName,
                        icon: Icons.map_outlined,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  _buildSection(
                    title: t('fields.bio'),
                    children: [
                      Text(
                        user.bio?.trim().isNotEmpty == true
                            ? user.bio!.trim()
                            : t('notUpdated'),
                        style: TextStyle(
                          fontSize: FontSizes.standard,
                          height: 1.5,
                          color: user.bio?.trim().isNotEmpty == true
                              ? DefaultColors.textPrimary
                              : DefaultColors.textHint,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  AppButton(
                    text: t('profileEditTitle'),
                    type: AppButtonType.outline,
                    icon: const Icon(
                      Icons.edit_outlined,
                      size: 18,
                      color: DefaultColors.primary,
                    ),
                    onPressed: () => context.push(AppRoutes.editProfile),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
