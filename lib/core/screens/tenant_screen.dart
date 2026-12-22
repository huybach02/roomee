import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/chat/presentation/screens/tenant_conversation_list_screen.dart';
import 'package:roomee/features/chat/presentation/widgets/chat_badge.dart';
import 'package:roomee/features/home/presentation/widgets/home_feed_view.dart';
import 'package:roomee/features/menu/presentation/screens/menu_screen.dart';
import 'package:roomee/features/notification/presentation/widgets/notification_badge.dart';
import 'package:roomee/utils/constanst.dart';

/// Màn hình Dashboard dành cho Người thuê trọ ĐÃ CÓ hợp đồng (hasContract = true).
/// Sau này sẽ là dashboard quản lý phòng thuê, hóa đơn điện nước, yêu cầu sửa chữa...
class TenantScreen extends StatefulWidget {
  const TenantScreen({super.key});

  @override
  State<TenantScreen> createState() => _TenantScreenState();
}

class _TenantScreenState extends State<TenantScreen> {
  int _selectedIndex = 0;

  String _getAppBarTitle(int index) {
    switch (index) {
      case 1:
        return t('navMyRental');
      case 2:
        return t('navMessages');
      case 3:
        return t('navMenu');
      case 0:
      default:
        return t('tenantDashboardTitle');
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

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context);
    return Scaffold(
      backgroundColor: DefaultColors.white,
      appBar: _selectedIndex == 0
          ? null
          : AppBar(
              backgroundColor: DefaultColors.white,
              elevation: 0,
              title: Text(
                _getAppBarTitle(_selectedIndex),
                style: const TextStyle(
                  color: DefaultColors.primary,
                  fontSize: FontSizes.medium,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
      body: BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is Unauthenticated) {
            context.go(AppRoutes.welcome);
          }
        },
        child: IndexedStack(
          index: _selectedIndex,
          children: [
            const HomeFeedView(),
            _buildPlaceholderTab('navMyRental', Icons.meeting_room_outlined),
            const TenantConversationListScreen(),
            const MenuScreen(),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: (index) {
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
        items: List.generate(tenantNavItems.length, (index) {
          final item = tenantNavItems[index];
          final isMenu = index == tenantNavItems.length - 1;
          Widget icon(IconData data) => isMenu
              ? NotificationBadge(child: Icon(data))
              : index == 2
              ? ChatBadge(child: Icon(data))
              : Icon(data);
          return BottomNavigationBarItem(
            icon: icon(item.icon),
            activeIcon: icon(item.activeIcon),
            label: t(item.labelKey),
          );
        }),
      ),
    );
  }
}
