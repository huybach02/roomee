import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/bloc/locale/locale_cubit.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_bottom_sheet.dart';
import 'package:roomee/core/widgets/app_confirm_dialog.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/notification/presentation/widgets/notification_badge.dart';
import 'package:roomee/utils/constanst.dart';

class MenuScreen extends StatelessWidget {
  const MenuScreen({super.key});

  LocaleCubit? _localeCubitOf(BuildContext context) {
    try {
      return context.read<LocaleCubit>();
    } on ProviderNotFoundException {
      return null;
    }
  }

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

  Future<void> _showLanguageSheet(
    BuildContext context,
    String currentCode,
  ) async {
    final selectedCode = await AppBottomSheet.show<String>(
      context,
      title: t('menuLanguage'),
      subtitle: t('menuLanguageSubtitle'),
      builder: (sheetContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _LanguageOptionTile(
                title: t('languageVietnamese'),
                subtitle: 'Tiếng Việt (VN)',
                isSelected: currentCode == 'vi',
                onTap: () => Navigator.of(sheetContext).pop('vi'),
              ),
              const SizedBox(height: 10),
              _LanguageOptionTile(
                title: t('languageEnglish'),
                subtitle: 'English (EN)',
                isSelected: currentCode == 'en',
                onTap: () => Navigator.of(sheetContext).pop('en'),
              ),
            ],
          ),
        );
      },
    );

    if (selectedCode != null && selectedCode != currentCode && context.mounted) {
      await _localeCubitOf(context)?.setLocale(Locale(selectedCode));
    }
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final confirmed = await AppConfirmDialog.show(
      context,
      title: t('logoutConfirmTitle'),
      message: t('logoutConfirmMessage'),
      confirmText: t('logout'),
      cancelText: t('cancel'),
      isDanger: true,
    );

    if (confirmed == true && context.mounted) {
      context.read<AuthBloc>().add(const AuthLogoutEvent());
    }
  }

  Widget _buildProfileHeader(BuildContext context, UserModel? user) {
    final displayName = user?.displayName ?? '';
    final email = user?.email ?? '';
    final role = user?.role;

    return Material(
      color: DefaultColors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => context.push(AppRoutes.profile),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: DefaultColors.border),
          ),
          child: Row(
            children: [
              AppAvatar(
                imageUrl: user?.avatarUrl,
                initials: user?.initials,
                fallbackIcon: Icons.person_outline_rounded,
                color: DefaultColors.primary,
                size: 58,
                isCircle: true,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: FontSizes.standardUp,
                        fontWeight: FontWeight.bold,
                        color: DefaultColors.textPrimary,
                      ),
                    ),
                    if (email.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: FontSizes.small,
                          color: DefaultColors.textSecondary,
                        ),
                      ),
                    ],
                    if (role != null) ...[
                      const SizedBox(height: 8),
                      AppBadge(
                        text: _roleLabel(role),
                        color: _roleColor(role),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                color: DefaultColors.textHint,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: FontSizes.small,
          fontWeight: FontWeight.w700,
          color: DefaultColors.textSecondary,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Widget _buildGroupCard(List<Widget> children) {
    return Container(
      decoration: BoxDecoration(
        color: DefaultColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DefaultColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Theo dõi locale hiện tại để tự động rebuild khi người dùng đổi ngôn ngữ.
    final currentLocaleCode = Localizations.localeOf(context).languageCode;
    final currentLanguageLabel = currentLocaleCode == 'en'
        ? t('languageEnglish')
        : t('languageVietnamese');

    return Container(
      color: DefaultColors.background,
      child: BlocBuilder<AuthBloc, AuthState>(
        builder: (context, authState) {
          final user = authState is Authenticated ? authState.user : null;

          return SafeArea(
            top: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                _buildProfileHeader(context, user),
                const SizedBox(height: 20),

                _buildGroupCard([
                  _MenuTile(
                    icon: Icons.notifications_none_rounded,
                    iconColor: DefaultColors.secondary,
                    title: t('menuNotifications'),
                    subtitle: t('menuNotificationsSubtitle'),
                    showUnreadBadge: true,
                    onTap: () => context.push(AppRoutes.notifications),
                  ),
                ]),
                const SizedBox(height: 20),

                _buildSectionTitle(t('menuAccountSection')),
                _buildGroupCard([
                  _MenuTile(
                    icon: Icons.person_outline_rounded,
                    iconColor: DefaultColors.primary,
                    title: t('menuProfile'),
                    subtitle: t('menuProfileSubtitle'),
                    onTap: () => context.push(AppRoutes.profile),
                  ),
                  const Divider(
                    height: 1,
                    indent: 62,
                    color: DefaultColors.divider,
                  ),
                  _MenuTile(
                    icon: Icons.lock_outline_rounded,
                    iconColor: DefaultColors.secondary,
                    title: t('menuChangePassword'),
                    subtitle: t('menuChangePasswordSubtitle'),
                    onTap: () => context.push(AppRoutes.changePassword),
                  ),
                ]),
                const SizedBox(height: 20),

                _buildSectionTitle(t('menuSettingsSection')),
                _buildGroupCard([
                  _MenuTile(
                    icon: Icons.language_rounded,
                    iconColor: DefaultColors.info,
                    title: t('menuLanguage'),
                    trailingText: currentLanguageLabel,
                    onTap: () => _showLanguageSheet(context, currentLocaleCode),
                  ),
                ]),
                const SizedBox(height: 20),

                _buildGroupCard([
                  _MenuTile(
                    icon: Icons.logout_rounded,
                    iconColor: DefaultColors.danger,
                    title: t('logout'),
                    titleColor: DefaultColors.danger,
                    showChevron: false,
                    onTap: () => _confirmLogout(context),
                  ),
                ]),
                const SizedBox(height: 24),

                Center(
                  child: Text(
                    t('appVersionLabel', {'version': appVersion}),
                    style: const TextStyle(
                      fontSize: FontSizes.small,
                      color: DefaultColors.textHint,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final String? trailingText;
  final Color? titleColor;
  final bool showChevron;
  final bool showUnreadBadge;
  final VoidCallback onTap;

  const _MenuTile({
    required this.icon,
    required this.iconColor,
    required this.title,
    this.subtitle,
    this.trailingText,
    this.titleColor,
    this.showChevron = true,
    this.showUnreadBadge = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final iconBox = Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: iconColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 20, color: iconColor),
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              showUnreadBadge ? NotificationBadge(child: iconBox) : iconBox,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: FontSizes.standard,
                        fontWeight: FontWeight.w600,
                        color: titleColor ?? DefaultColors.textPrimary,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          fontSize: FontSizes.small,
                          color: DefaultColors.textSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailingText != null && trailingText!.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  trailingText!,
                  style: const TextStyle(
                    fontSize: FontSizes.small,
                    fontWeight: FontWeight.w600,
                    color: DefaultColors.textSecondary,
                  ),
                ),
              ],
              if (showChevron) ...[
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: DefaultColors.textHint,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguageOptionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool isSelected;
  final VoidCallback onTap;

  const _LanguageOptionTile({
    required this.title,
    required this.subtitle,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSelected
          ? DefaultColors.primary.withValues(alpha: 0.06)
          : DefaultColors.white,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? DefaultColors.primary : DefaultColors.border,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: FontSizes.standard,
                        fontWeight: FontWeight.w600,
                        color: isSelected
                            ? DefaultColors.primary
                            : DefaultColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: FontSizes.small,
                        color: DefaultColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (isSelected)
                const Icon(
                  Icons.check_circle_rounded,
                  color: DefaultColors.primary,
                  size: 22,
                )
              else
                const Icon(
                  Icons.radio_button_unchecked_rounded,
                  color: DefaultColors.border,
                  size: 22,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
