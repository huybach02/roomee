import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/bloc/active_workspace/active_workspace_cubit.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/permission/permission_cubit.dart';
import 'package:roomee/core/permission/permission_extension.dart';
import 'package:roomee/core/permission/permission_keys.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_color_picker.dart';
import 'package:roomee/core/widgets/app_confirm_dialog.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/app_icon_picker.dart';
import 'package:roomee/core/widgets/app_sidebar.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/listing/presentation/bloc/listing_bloc.dart';
import 'package:roomee/features/listing/presentation/screens/list_listing_screen.dart';
import 'package:roomee/features/menu/presentation/screens/menu_screen.dart';
import 'package:roomee/features/notification/presentation/widgets/notification_badge.dart';
import 'package:roomee/features/role/presentation/screens/list_role_screen.dart';
import 'package:roomee/features/room/presentation/screens/room_screen.dart';
import 'package:roomee/features/service_fee/presentation/bloc/service_fee_bloc.dart';
import 'package:roomee/features/service_fee/presentation/screens/service_fee_screen.dart';
import 'package:roomee/features/staff/presentation/bloc/staff_bloc.dart';
import 'package:roomee/features/staff/presentation/screens/list_staff_screen.dart';
import 'package:roomee/features/workspace/presentation/widgets/workspace_switcher_sheet.dart';
import 'package:roomee/utils/constanst.dart';

/// Màn hình Dashboard dành cho Chủ trọ / Nhân viên quản lý (role = landlord | staff | admin).
class LandlordScreen extends StatefulWidget {
  final int initialTabIndex;

  const LandlordScreen({super.key, this.initialTabIndex = 0});

  @override
  State<LandlordScreen> createState() => _LandlordScreenState();
}

class _LandlordScreenState extends State<LandlordScreen> {
  static const String _statisticsModuleKey = 'statistics';
  static const String _roomsModuleKey = 'rooms';
  static const String _staffModuleKey = 'staff';
  static const String _serviceFeeModuleKey = 'service_fees';
  static const String _listingModuleKey = 'listings';
  static const String _rolesModuleKey = 'roles';

  static const List<AppSidebarItem> _sidebarItems = [
    AppSidebarItem(
      key: _statisticsModuleKey,
      labelKey: 'sidebarStatistics',
      icon: Icons.analytics_outlined,
      activeIcon: Icons.analytics,
    ),
    AppSidebarItem(
      key: _roomsModuleKey,
      labelKey: 'sidebarRooms',
      icon: Icons.meeting_room_outlined,
      activeIcon: Icons.meeting_room,
      requiredPermission: Perm.roomView,
    ),
    AppSidebarItem(
      key: _staffModuleKey,
      labelKey: 'sidebarStaff',
      icon: Icons.badge_outlined,
      activeIcon: Icons.badge,
      requiredPermission: Perm.staffView,
    ),
    AppSidebarItem(
      key: _serviceFeeModuleKey,
      labelKey: 'sidebarServiceFees',
      icon: Icons.receipt_long_outlined,
      activeIcon: Icons.receipt_long,
      requiredPermission: Perm.serviceFeeView,
    ),
    AppSidebarItem(
      key: _listingModuleKey,
      labelKey: 'sidebarListings',
      icon: Icons.campaign_outlined,
      activeIcon: Icons.campaign,
      requiredPermission: Perm.listingView,
    ),
    AppSidebarItem(
      key: _rolesModuleKey,
      labelKey: 'roles',
      icon: Icons.admin_panel_settings_outlined,
      activeIcon: Icons.admin_panel_settings,
      ownerOnly: true,
    ),
  ];

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _selectedIndex = 0;
  String _activeModuleKey = _statisticsModuleKey;

  /// Tab Phí dịch vụ đang sửa và có thay đổi chưa lưu (để chặn điều hướng).
  final ValueNotifier<bool> _serviceFeeDirty = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _serviceFeeDirty.dispose();
    super.dispose();
  }

  /// Đang sửa phí dịch vụ mà rời tab → hỏi có bỏ thay đổi không.
  Future<bool> _confirmLeaveServiceFee() async {
    if (!_serviceFeeDirty.value) return true;

    final discard = await AppConfirmDialog.show(
      context,
      title: t('serviceFeeDiscardTitle'),
      message: t('serviceFeeDiscardDesc'),
      confirmText: t('serviceFeeDiscardConfirm'),
      cancelText: t('cancel'),
      isDanger: true,
    );
    return discard == true;
  }

  /// Lọc theo quyền tại workspace đang chọn. Thống kê luôn hiện.
  /// Chưa chọn workspace → giữ đủ mục (mỗi mục tự hiện "Chọn khu trọ").
  List<AppSidebarItem> get _visibleSidebarItems {
    final activeWsId = context
        .read<ActiveWorkspaceCubit>()
        .state
        .activeWorkspace
        ?.id;
    if (activeWsId == null) return _sidebarItems;
    return _sidebarItems.where((item) {
      if (item.ownerOnly) return context.isWorkspaceOwnerOf(activeWsId);
      final permission = item.requiredPermission;
      return permission == null || context.can(permission);
    }).toList();
  }

  /// Mục đang mở bị ẩn (vd. vừa mất quyền) → hiển thị Thống kê.
  AppSidebarItem get _activeSidebarItem => _visibleSidebarItems.firstWhere(
    (item) => item.key == _activeModuleKey,
    orElse: () => _sidebarItems.first,
  );

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialTabIndex;
    final cubit = context.read<ActiveWorkspaceCubit>();
    if (cubit.state.workspaces.isEmpty && !cubit.state.isLoading) {
      cubit.loadWorkspaces();
    }
  }

  String _getAppBarTitle(int index) {
    switch (index) {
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
    if (!await _confirmLeaveServiceFee() || !mounted) return;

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
      await context.read<ActiveWorkspaceCubit>().selectWorkspace(
        result.workspace!,
      );
      if (mounted) {
        setState(() {
          _selectedIndex = 2;
          _activeModuleKey = _statisticsModuleKey;
        });
      }
    }
  }

  Future<void> _onSidebarItemSelected(AppSidebarItem item) async {
    _scaffoldKey.currentState?.closeDrawer();
    if (!await _confirmLeaveServiceFee() || !mounted) return;
    setState(() {
      _selectedIndex = 2;
      _activeModuleKey = item.key;
    });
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

  Widget _buildRoomsTab(ActiveWorkspaceState wsState) {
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

    return RoomScreen(
      key: ValueKey(activeWs.id),
      workspaceId: activeWs.id,
      isActive: _selectedIndex == 2,
    );
  }

  Widget _buildStaffTab(ActiveWorkspaceState wsState) {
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

    return BlocProvider<StaffBloc>(
      key: ValueKey('staff-${activeWs.id}'),
      create: (context) => StaffBloc(realtimeClient: realtimeClientOf(context)),
      child: ListStaffScreen(workspaceId: activeWs.id, embedded: true),
    );
  }

  Widget _buildServiceFeeTab(ActiveWorkspaceState wsState) {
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

    return BlocProvider<ServiceFeeBloc>(
      key: ValueKey('service-fee-${activeWs.id}'),
      create: (context) =>
          ServiceFeeBloc(realtimeClient: realtimeClientOf(context)),
      child: BlocListener<ServiceFeeBloc, ServiceFeeState>(
        listener: (context, state) {
          final dirty = state is ServiceFeeLoaded && state.isDirty;
          if (_serviceFeeDirty.value != dirty) _serviceFeeDirty.value = dirty;
        },
        child: ServiceFeeScreen(workspaceId: activeWs.id, embedded: true),
      ),
    );
  }

  Widget _buildListingTab(ActiveWorkspaceState wsState) {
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

    return BlocProvider<ListingBloc>(
      key: ValueKey('listing-${activeWs.id}'),
      create: (context) =>
          ListingBloc(realtimeClient: realtimeClientOf(context)),
      child: ListListingScreen(workspaceId: activeWs.id),
    );
  }

  Widget _buildRolesTab(ActiveWorkspaceState wsState) {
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

    return ListRoleScreen(
      key: ValueKey('roles-${activeWs.id}'),
      workspaceId: activeWs.id,
      onViewStaffs: () => setState(() => _activeModuleKey = _staffModuleKey),
    );
  }

  /// Nhân sự chưa có quyền nào ở workspace đang chọn → thông báo thay cho Thống kê.
  Widget _buildStatisticsTab(ActiveWorkspaceState wsState) {
    final activeWsId = wsState.activeWorkspace?.id;
    final permissionState = context.read<PermissionCubit>().state;
    final workspacePermission = permissionState.byWorkspace[activeWsId];
    final hasNoPermission =
        activeWsId != null &&
        permissionState.isLoaded &&
        !(workspacePermission?.isOwner ?? false) &&
        (workspacePermission?.permissions.isEmpty ?? true);

    if (hasNoPermission) {
      return AppEmptyState(
        icon: Icons.lock_outline_rounded,
        title: t('noPermissionInWorkspace'),
        subtitle: t('noPermissionInWorkspaceSubtitle'),
      );
    }

    return _buildPlaceholderTab('sidebarStatistics', Icons.analytics_outlined);
  }

  Widget _buildModuleContent(ActiveWorkspaceState wsState) {
    switch (_activeSidebarItem.key) {
      case _roomsModuleKey:
        return _buildRoomsTab(wsState);
      case _staffModuleKey:
        return _buildStaffTab(wsState);
      case _serviceFeeModuleKey:
        return _buildServiceFeeTab(wsState);
      case _listingModuleKey:
        return _buildListingTab(wsState);
      case _rolesModuleKey:
        return _buildRolesTab(wsState);
      case _statisticsModuleKey:
      default:
        return _buildStatisticsTab(wsState);
    }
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
    final wsLabel = activeWs.code.isNotEmpty ? activeWs.code : activeWs.name;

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

  Widget _buildAppBarTitle(WorkspaceModel? activeWs) {
    final titleStyle = const TextStyle(
      color: DefaultColors.primary,
      fontSize: FontSizes.medium,
      fontWeight: FontWeight.bold,
    );
    final titleText = _selectedIndex == 2
        ? t(_activeSidebarItem.labelKey)
        : _getAppBarTitle(_selectedIndex);
    final title = Text(titleText, style: titleStyle);

    if (_selectedIndex != 2 || activeWs == null) return title;

    final wsColor = AppColorPicker.parseHex(activeWs.color);
    final wsIcon =
        AppIconCatalog.findByKey(activeWs.icon) ?? activeWs.type.defaultIcon;

    return Row(
      children: [
        title,
        const Spacer(),
        Icon(wsIcon, size: 18, color: wsColor),
        if (activeWs.code.isNotEmpty) ...[
          const SizedBox(width: 6),
          AppBadge(
            text: activeWs.code,
            colorHex: activeWs.color,
            uppercase: true,
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context);
    final activeWsState = context.watch<ActiveWorkspaceCubit>().state;

    context.watch<PermissionCubit>();

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: DefaultColors.white,
      drawer: _selectedIndex == 2
          ? AppSidebar(
              items: _visibleSidebarItems,
              selectedKey: _activeSidebarItem.key,
              onSelected: _onSidebarItemSelected,
            )
          : null,
      appBar: AppBar(
        backgroundColor: DefaultColors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        leading: _selectedIndex == 2
            ? IconButton(
                icon: const Icon(Icons.menu_rounded),
                color: DefaultColors.primary,
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              )
            : null,
        title: _buildAppBarTitle(activeWsState.activeWorkspace),
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          _buildHomeDashboard(context),
          const SizedBox.shrink(),
          _buildModuleContent(activeWsState),
          _buildPlaceholderTab('navMessages', Icons.chat_bubble_outline),
          const MenuScreen(),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) async {
          if (index == 1) {
            await _openWorkspaceSwitcher();
            return;
          }
          if (!await _confirmLeaveServiceFee() || !mounted) return;
          setState(() {
            _selectedIndex = index;
            if (index == 2) {
              _activeModuleKey = _statisticsModuleKey;
            }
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
          if (index == 4) {
            return BottomNavigationBarItem(
              icon: NotificationBadge(child: Icon(item.icon)),
              activeIcon: NotificationBadge(child: Icon(item.activeIcon)),
              label: t(item.labelKey),
            );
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
