import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/bloc/active_workspace/active_workspace_cubit.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/utils/constanst.dart';

/// Màn hình điều phối (Wrapper / Router Dispatcher).
/// Sau khi đăng nhập thành công, app sẽ chuyển đến screen này.
/// Screen này kiểm tra vai trò (role) và trạng thái hợp đồng (hasContract) của user
/// để tự động chuyển tiếp tới màn hình tương ứng:
/// - Tenant + hasContract == false -> HomeScreen (Tìm trọ, xem tin đăng)
/// - Tenant + hasContract == true  -> TenantScreen (Dashboard quản lý phòng thuê)
/// - Landlord / Staff              -> LandlordScreen (Dashboard quản lý nhà trọ)
class WrapperScreen extends StatefulWidget {
  const WrapperScreen({super.key});

  @override
  State<WrapperScreen> createState() => _WrapperScreenState();
}

class _WrapperScreenState extends State<WrapperScreen> {
  bool _redirecting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _redirect(context.read<AuthBloc>().state);
    });
  }

  Future<void> _redirect(AuthState state) async {
    if (!mounted || _redirecting) return;

    if (state is Authenticated) {
      final user = state.user;
      if (user == null) {
        context.go(AppRoutes.welcome);
        return;
      }

      if (user.role == UserRole.landlord || user.role == UserRole.staff) {
        await _redirectToLandlord();
      } else if (user.role == UserRole.tenant) {
        if (user.hasContract) {
          context.go(AppRoutes.tenant);
        } else {
          context.go(AppRoutes.home);
        }
      } else {
        context.go(AppRoutes.home);
      }
    } else if (state is Unauthenticated) {
      context.go(AppRoutes.welcome);
    }
  }

  Future<void> _redirectToLandlord() async {
    _redirecting = true;

    final cubit = context.read<ActiveWorkspaceCubit>();
    await cubit.loadWorkspaces();
    if (!mounted) return;

    final latest = context.read<AuthBloc>().state;
    final latestUser = latest is Authenticated ? latest.user : null;
    final isStillLandlord =
        latestUser?.role == UserRole.landlord ||
        latestUser?.role == UserRole.staff;
    if (!isStillLandlord) {
      _redirecting = false;
      _redirect(latest);
      return;
    }

    final wsState = cubit.state;
    final hasWorkspace =
        wsState.errorMessage == null && wsState.activeWorkspace != null;
    context.go(AppRoutes.landlord, extra: hasWorkspace ? 2 : 0);
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthBloc, AuthState>(
      listener: (context, state) => _redirect(state),
      child: const Scaffold(
        backgroundColor: DefaultColors.white,
        body: Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(DefaultColors.primary),
          ),
        ),
      ),
    );
  }
}
