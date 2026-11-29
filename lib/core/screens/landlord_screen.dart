import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/bloc/active_workspace/active_workspace_cubit.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_color_picker.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/app_icon_picker.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/workspace/presentation/widgets/workspace_switcher_sheet.dart';
import 'package:roomee/utils/constanst.dart';

/// Màn hình Dashboard dành cho Chủ trọ / Nhân viên quản lý (role = landlord | staff | admin).
class LandlordScreen extends StatefulWidget {
  const LandlordScreen({super.key});

  @override
  State<LandlordScreen> createState() => _LandlordScreenState();
}

class _LandlordScreenState extends State<LandlordScreen> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<ActiveWorkspaceCubit>();
    if (cubit.state.workspaces.isEmpty && !cubit.state.isLoading) {
      cubit.loadWorkspaces();
    }
  }

  String _getAppBarTitle(int index) {
    switch (index) {
      case 2:
        return t('navManageRentals');
      case 3:
        return t('navMessages');
      case 4:
        return t('navMenu');
      case 0:
      default:
        return t('landlordDashboardTitle');
    }
  }

  Future<void> _openWorkspaceSwitcher() async {
    final result = await WorkspaceSwitcherSheet.show(context);
    if (!mounted || result == null) return;

    if (result.seeAll) {
      await context.push(AppRoutes.workspace);
      if (mounted) {
        context.read<ActiveWorkspaceCubit>().loadWorkspaces();
      }
      return;
    }

    if (result.workspace != null) {
      await context
          .read<ActiveWorkspaceCubit>()
          .selectWorkspace(result.workspace!);
      if (mounted) {
        setState(() {
          _selectedIndex = 2;
        });
      }
    }
  }

  Widget _buildPlaceholderTab(String titleKey, IconData icon) {
    return SafeArea(
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 64, color: DefaultColors.primary),
            const SizedBox(height: 16),
            Text(
              t(titleKey),
              style: const TextStyle(
                fontSize: FontSizes.medium,
                fontWeight: FontWeight.bold,
                color: DefaultColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildManageRentalsTab(ActiveWorkspaceState wsState) {
    final activeWs = wsState.activeWorkspace;

    if (activeWs == null) {
      if (wsState.isLoading) {
        return const Center(
          child: CircularProgressIndicator(color: DefaultColors.primary),
        );
      }

      return AppEmptyState(
        icon: Icons.domain_add_outlined,
        title: t('noWorkspaceSelectedTitle'),
        subtitle: t('noWorkspaceSelectedSubtitle'),
        action: SizedBox(
          width: 190,
          child: AppButton(
            text: t('selectWorkspaceButton'),
            onPressed: _openWorkspaceSwitcher,
          ),
        ),
      );
    }

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: _openWorkspaceSwitcher,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: DefaultColors.background,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: DefaultColors.border),
                ),
                child: Row(
                  children: [
                    AppAvatar(
                      iconKey: activeWs.icon,
                      colorHex: activeWs.color,
                      fallbackIcon: activeWs.type.defaultIcon,
                      size: 44,
                      iconSize: 24,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            activeWs.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: FontSizes.standardUp,
                              fontWeight: FontWeight.bold,
                              color: DefaultColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (activeWs.code.isNotEmpty)
                                AppBadge(
                                  text: activeWs.code,
                                  colorHex: activeWs.color,
                                  uppercase: true,
                                ),
                              if (!activeWs.isActive)
                                AppBadge(
                                  text: t('workspaceStatusInactive'),
                                  color: DefaultColors.danger,
                                  fontSize: FontSizes.small - 2,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          t('changeWorkspace'),
                          style: const TextStyle(
                            fontSize: FontSizes.small,
                            fontWeight: FontWeight.w600,
                            color: DefaultColors.primary,
                          ),
                        ),
                        const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 18,
                          color: DefaultColors.primary,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.apartment_outlined,
                      size: 64,
                      color: AppColorPicker.parseHex(activeWs.color),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      t('navManageRentals'),
                      style: const TextStyle(
                        fontSize: FontSizes.medium,
                        fontWeight: FontWeight.bold,
                        color: DefaultColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHomeDashboard(BuildContext context) {
    return BlocConsumer<AuthBloc, AuthState>(
      listener: (context, state) {
        if (state is Unauthenticated) {
          context.go(AppRoutes.welcome);
        }
      },
      builder: (context, state) {
        final user = state is Authenticated ? state.user : null;
        final displayName = user?.fullName?.isNotEmpty == true
            ? user!.fullName!
            : (user?.email ?? 'Landlord');

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.domain_rounded,
                    size: 64,
                    color: DefaultColors.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    t('welcomeUser', {'name': displayName}),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: FontSizes.medium,
                      fontWeight: FontWeight.bold,
                      color: DefaultColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    t('landlordDashboardSubtitle'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: FontSizes.standard,
                      color: DefaultColors.textSecondary,
                    ),
                  ),
                  if (user?.role != null) ...[
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '${t('userRole')}: ',
                          style: const TextStyle(
                            fontSize: FontSizes.standard,
                            color: DefaultColors.textSecondary,
                          ),
                        ),
                        Text(
                          user!.role.name.toUpperCase(),
                          style: const TextStyle(
                            fontSize: FontSizes.standard,
                            fontWeight: FontWeight.bold,
                            color: DefaultColors.secondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (user?.email != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      user!.email,
                      style: const TextStyle(
                        fontSize: FontSizes.standard,
                        color: DefaultColors.textSecondary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 32),
                  AppButton(
                    text: t('logout'),
                    type: AppButtonType.outline,
                    onPressed: () {
                      context.read<AuthBloc>().add(const AuthLogoutEvent());
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  BottomNavigationBarItem _buildWorkspaceNavItem(
    AppNavItem item,
    WorkspaceModel? activeWs,
  ) {
    if (activeWs == null) {
      return BottomNavigationBarItem(
        icon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(item.icon),
            const Icon(Icons.keyboard_arrow_up_rounded, size: 16),
          ],
        ),
        activeIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(item.activeIcon),
            const Icon(Icons.keyboard_arrow_up_rounded, size: 16),
          ],
        ),
        label: t(item.labelKey),
      );
    }

    final wsColor = AppColorPicker.parseHex(activeWs.color);
    final wsIcon =
        AppIconCatalog.findByKey(activeWs.icon) ?? activeWs.type.defaultIcon;
    final wsLabel =
        activeWs.code.isNotEmpty ? activeWs.code : activeWs.name;

    return BottomNavigationBarItem(
      icon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(wsIcon, color: wsColor),
          const Icon(Icons.keyboard_arrow_up_rounded, size: 16),
        ],
      ),
      activeIcon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(wsIcon, color: wsColor),
          const Icon(Icons.keyboard_arrow_up_rounded, size: 16),
        ],
      ),
      label: wsLabel,
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeWsState = context.watch<ActiveWorkspaceCubit>().state;

    return Scaffold(
      backgroundColor: DefaultColors.white,
      appBar: AppBar(
        backgroundColor: DefaultColors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Text(
          _getAppBarTitle(_selectedIndex),
          style: const TextStyle(
            color: DefaultColors.primary,
            fontSize: FontSizes.medium,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          _buildHomeDashboard(context),
          const SizedBox.shrink(),
          _buildManageRentalsTab(activeWsState),
          _buildPlaceholderTab('navMessages', Icons.chat_bubble_outline),
          _buildPlaceholderTab('navMenu', Icons.menu),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) {
          if (index == 1) {
            _openWorkspaceSwitcher();
            return;
          }
          setState(() {
            _selectedIndex = index;
          });
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: DefaultColors.white,
        selectedItemColor: DefaultColors.primary,
        unselectedItemColor: DefaultColors.textSecondary,
        selectedFontSize: FontSizes.small,
        unselectedFontSize: FontSizes.small,
        elevation: 8,
        items: List.generate(landlordNavItems.length, (index) {
          final item = landlordNavItems[index];
          if (index == 1) {
            return _buildWorkspaceNavItem(item, activeWsState.activeWorkspace);
          }
          return BottomNavigationBarItem(
            icon: Icon(item.icon),
            activeIcon: Icon(item.activeIcon),
            label: t(item.labelKey),
          );
        }),
      ),
    );
  }
}
