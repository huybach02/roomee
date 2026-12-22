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

/// Màn hình Home dành cho Người thuê trọ CHƯA có hợp đồng thuê trọ (hasContract = false).
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  String _getAppBarTitle(int index) {
    switch (index) {
      case 1:
        return t('navMessages');
      case 2:
        return t('navMenu');
      case 0:
      default:
        return t('homeTitle');
    }
  }

  @override
  Widget build(BuildContext context) {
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
        items: List.generate(guestTenantNavItems.length, (index) {
          final item = guestTenantNavItems[index];
          final isMenu = index == guestTenantNavItems.length - 1;
          Widget icon(IconData data) => isMenu
              ? NotificationBadge(child: Icon(data))
              : index == 1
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
