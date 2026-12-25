import 'package:flutter/cupertino.dart' show CupertinoPage;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/permission/permission_route_guard.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/screens/home_screen.dart';
import 'package:roomee/core/screens/landlord_screen.dart';
import 'package:roomee/core/screens/tenant_screen.dart';
import 'package:roomee/core/screens/welcome_screen.dart';
import 'package:roomee/core/screens/wrapper_screen.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:roomee/features/auth/presentation/screens/login_screen.dart';
import 'package:roomee/features/auth/presentation/screens/otp_screen.dart';
import 'package:roomee/features/auth/presentation/screens/register_screen.dart';
import 'package:roomee/features/auth/presentation/screens/reset_password_screen.dart';
import 'package:roomee/features/chat/data/internal_chat_repository.dart';
import 'package:roomee/features/chat/presentation/bloc/conversation_bloc.dart';
import 'package:roomee/features/chat/presentation/screens/conversation_list_screen.dart';
import 'package:roomee/features/chat/presentation/screens/conversation_screen.dart';
import 'package:roomee/features/home/presentation/screens/home_listing_detail_screen.dart';
import 'package:roomee/features/listing/presentation/bloc/listing_bloc.dart';
import 'package:roomee/features/listing/presentation/screens/listing_form_screen.dart';
import 'package:roomee/features/listing/presentation/screens/listing_preview_screen.dart';
import 'package:roomee/features/menu/presentation/screens/change_password_screen.dart';
import 'package:roomee/features/menu/presentation/screens/profile_edit_screen.dart';
import 'package:roomee/features/menu/presentation/screens/profile_screen.dart';
import 'package:roomee/features/notification/presentation/bloc/notification_bloc.dart';
import 'package:roomee/features/notification/presentation/screens/notification_list_screen.dart';
import 'package:roomee/features/notification/presentation/widgets/notification_badge.dart';
import 'package:roomee/features/role/data/models/permission_catalog_model.dart';
import 'package:roomee/features/role/data/models/role_assignment_model.dart';
import 'package:roomee/features/role/data/models/role_model.dart';
import 'package:roomee/features/role/presentation/bloc/permission_catalog_cubit.dart';
import 'package:roomee/features/role/presentation/bloc/role_bloc.dart';
import 'package:roomee/features/role/presentation/bloc/staff_role_bloc.dart';
import 'package:roomee/features/role/presentation/screens/assignment_permission_screen.dart';
import 'package:roomee/features/role/presentation/screens/detail_role_screen.dart';
import 'package:roomee/features/role/presentation/screens/role_form_screen.dart';
import 'package:roomee/features/room/presentation/bloc/room_bloc.dart';
import 'package:roomee/features/room/presentation/screens/detail_room_screen.dart';
import 'package:roomee/features/room/presentation/screens/room_form_screen.dart';
import 'package:roomee/features/service_fee/presentation/bloc/service_fee_bloc.dart';
import 'package:roomee/features/service_fee/presentation/screens/service_fee_screen.dart';
import 'package:roomee/features/staff/presentation/bloc/staff_bloc.dart';
import 'package:roomee/features/staff/presentation/screens/detail_staff_screen.dart';
import 'package:roomee/features/staff/presentation/screens/list_staff_screen.dart';
import 'package:roomee/features/staff/presentation/screens/staff_form_screen.dart';
import 'package:roomee/features/workspace/presentation/screens/detail_workspace_screen.dart';
import 'package:roomee/features/workspace/presentation/screens/workspace_form_screen.dart';
import 'package:roomee/features/workspace/presentation/screens/workspace_screen.dart';
import 'package:roomee/core/models/models.dart';

class AppRoutes {
  AppRoutes._();

  static const String welcome = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String otp = '/otp';
  static const String forgotPassword = '/forgot-password';
  static const String resetPassword = '/reset-password';
  static const String wrapper = '/wrapper';
  static const String home = '/home';
  static const String tenant = '/tenant';
  static const String landlord = '/landlord';
  static const String workspace = '/workspace';
  static const String createWorkspace = '/workspace/create';
  static const String editWorkspace = '/workspace/edit';
  static const String workspaceDetail = '/workspace/detail';
  static const String createRoom = '/room/create';
  static const String editRoom = '/room/edit';
  static const String roomDetail = '/room/detail';
  static const String staff = '/staff';
  static const String serviceFee = '/service-fee';
  static const String createStaff = '/staff/create';
  static const String editStaff = '/staff/edit';
  static const String staffDetail = '/staff/detail';
  static const String createListing = '/listing/create';
  static const String editListing = '/listing/edit';
  static const String previewListing = '/listing/preview';
  static const String listingDetail = '/listings/detail';
  static const String roleForm = '/role/form';
  static const String roleDetail = '/role/detail';
  static const String assignmentPermission = '/role/assignment-permission';
  static const String profile = '/profile';
  static const String editProfile = '/profile/edit';
  static const String changePassword = '/change-password';
  static const String notifications = '/notifications';
  static const String conversation = '/conversation';
  static const String internalConversation = '/conversation/internal';
  static const String chatWorkspaceConversations =
      '/chat/workspace-conversations';
}

Page<void> _buildSlidePage(GoRouterState state, Widget child) {
  return CupertinoPage<void>(key: state.pageKey, child: child);
}

/// Socket realtime do `MyApp` cung cấp (không có khi test dựng router riêng).
IRealtimeClient? realtimeClientOf(BuildContext context) {
  try {
    return context.read<IRealtimeClient>();
  } on ProviderNotFoundException {
    return null;
  }
}

GoRouter createAppRouter({
  String initialLocation = AppRoutes.wrapper,
  GlobalKey<NavigatorState>? navigatorKey,
}) {
  return GoRouter(
    navigatorKey: navigatorKey,
    initialLocation: initialLocation,
    redirect: permissionRedirect,
    routes: [
      GoRoute(
        path: AppRoutes.welcome,
        name: 'welcome',
        pageBuilder: (context, state) =>
            _buildSlidePage(state, const WelcomeScreen()),
      ),
      GoRoute(
        path: AppRoutes.login,
        name: 'login',
        pageBuilder: (context, state) =>
            _buildSlidePage(state, const LoginScreen()),
      ),
      GoRoute(
        path: AppRoutes.register,
        name: 'register',
        pageBuilder: (context, state) =>
            _buildSlidePage(state, const RegisterScreen()),
      ),
      GoRoute(
        path: AppRoutes.otp,
        name: 'otp',
        pageBuilder: (context, state) {
          final extra = state.extra;
          String? destination;
          String? purpose;
          if (extra is Map<String, dynamic>) {
            destination = extra['destination'] as String?;
            purpose = extra['purpose'] as String?;
          } else if (extra is String) {
            destination = extra;
          }
          return _buildSlidePage(
            state,
            OtpScreen(destination: destination, purpose: purpose),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.forgotPassword,
        name: 'forgotPassword',
        pageBuilder: (context, state) =>
            _buildSlidePage(state, const ForgotPasswordScreen()),
      ),
      GoRoute(
        path: AppRoutes.resetPassword,
        name: 'resetPassword',
        pageBuilder: (context, state) {
          final extra = state.extra;
          final resetToken = extra is String ? extra : '';
          return _buildSlidePage(
            state,
            ResetPasswordScreen(resetToken: resetToken),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.wrapper,
        name: 'wrapper',
        pageBuilder: (context, state) =>
            _buildSlidePage(state, const WrapperScreen()),
      ),
      GoRoute(
        path: AppRoutes.home,
        name: 'home',
        pageBuilder: (context, state) =>
            _buildSlidePage(state, const HomeScreen()),
      ),
      GoRoute(
        path: AppRoutes.tenant,
        name: 'tenant',
        pageBuilder: (context, state) =>
            _buildSlidePage(state, const TenantScreen()),
      ),
      GoRoute(
        path: AppRoutes.landlord,
        name: 'landlord',
        pageBuilder: (context, state) {
          final initialTabIndex = state.extra is int ? state.extra as int : 0;
          return _buildSlidePage(
            state,
            LandlordScreen(initialTabIndex: initialTabIndex),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.workspace,
        name: 'workspace',
        pageBuilder: (context, state) =>
            _buildSlidePage(state, const WorkspaceScreen()),
      ),
      GoRoute(
        path: AppRoutes.createWorkspace,
        name: 'createWorkspace',
        pageBuilder: (context, state) =>
            _buildSlidePage(state, const WorkspaceFormScreen()),
      ),
      GoRoute(
        path: AppRoutes.editWorkspace,
        name: 'editWorkspace',
        pageBuilder: (context, state) {
          final workspace = state.extra as WorkspaceModel?;
          return _buildSlidePage(
            state,
            WorkspaceFormScreen(workspace: workspace),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.workspaceDetail,
        name: 'workspaceDetail',
        pageBuilder: (context, state) {
          final workspace = state.extra as WorkspaceModel;
          final authState = context.read<AuthBloc>().state;
          final currentUserId = authState is Authenticated
              ? authState.user?.id
              : null;
          return _buildSlidePage(
            state,
            DetailWorkspaceScreen(
              workspace: workspace,
              currentUserId: currentUserId,
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.createRoom,
        name: 'createRoom',
        pageBuilder: (context, state) {
          final extra = state.extra;
          final workspaceId = extra is Map<String, dynamic>
              ? extra['workspaceId'] as String? ?? ''
              : '';
          return _buildSlidePage(
            state,
            BlocProvider<RoomBloc>(
              create: (_) => RoomBloc(),
              child: RoomFormScreen(workspaceId: workspaceId),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.editRoom,
        name: 'editRoom',
        pageBuilder: (context, state) {
          final extra = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : const <String, dynamic>{};
          final workspaceId = extra['workspaceId'] as String? ?? '';
          final room = extra['room'] as RoomModel?;
          return _buildSlidePage(
            state,
            BlocProvider<RoomBloc>(
              create: (_) => RoomBloc(),
              child: RoomFormScreen(workspaceId: workspaceId, room: room),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.roomDetail,
        name: 'roomDetail',
        pageBuilder: (context, state) {
          final extra = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : const <String, dynamic>{};
          final workspaceId = extra['workspaceId'] as String? ?? '';
          final room = extra['room'] as RoomModel;
          return _buildSlidePage(
            state,
            DetailRoomScreen(workspaceId: workspaceId, room: room),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.staff,
        name: 'staff',
        pageBuilder: (context, state) {
          final extra = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : const <String, dynamic>{};
          final workspaceId = extra['workspaceId'] as String? ?? '';
          return _buildSlidePage(
            state,
            BlocProvider<StaffBloc>(
              create: (context) =>
                  StaffBloc(realtimeClient: realtimeClientOf(context)),
              child: ListStaffScreen(workspaceId: workspaceId),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.serviceFee,
        name: 'serviceFee',
        pageBuilder: (context, state) {
          final extra = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : const <String, dynamic>{};
          final workspaceId = extra['workspaceId'] as String? ?? '';
          return _buildSlidePage(
            state,
            BlocProvider<ServiceFeeBloc>(
              create: (context) =>
                  ServiceFeeBloc(realtimeClient: realtimeClientOf(context)),
              child: ServiceFeeScreen(workspaceId: workspaceId),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.createListing,
        name: 'createListing',
        pageBuilder: (context, state) {
          final extra = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : const <String, dynamic>{};
          final workspaceId = extra['workspaceId'] as String? ?? '';
          return _buildSlidePage(
            state,
            BlocProvider<ListingBloc>(
              create: (_) => ListingBloc(),
              child: ListingFormScreen(workspaceId: workspaceId),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.editListing,
        name: 'editListing',
        pageBuilder: (context, state) {
          final extra = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : const <String, dynamic>{};
          return _buildSlidePage(
            state,
            BlocProvider<ListingBloc>(
              create: (_) => ListingBloc(),
              child: ListingFormScreen(
                workspaceId: extra['workspaceId'] as String? ?? '',
                listingId: extra['listingId'] as String? ?? '',
              ),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.previewListing,
        name: 'previewListing',
        pageBuilder: (context, state) {
          final extra = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : const <String, dynamic>{};
          return _buildSlidePage(
            state,
            ListingPreviewScreen(
              workspaceId: extra['workspaceId'] as String? ?? '',
              listingId: extra['listingId'] as String?,
              detail: extra['detail'] as ListingDetailModel?,
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.listingDetail,
        name: 'listingDetail',
        pageBuilder: (context, state) {
          final extra = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : const <String, dynamic>{};
          return _buildSlidePage(
            state,
            HomeListingDetailScreen(
              listingId: extra['listingId'] as String? ?? '',
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.createStaff,
        name: 'createStaff',
        pageBuilder: (context, state) {
          final extra = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : const <String, dynamic>{};
          final workspaceId = extra['workspaceId'] as String? ?? '';
          return _buildSlidePage(
            state,
            BlocProvider<StaffBloc>(
              create: (_) => StaffBloc(),
              child: StaffFormScreen(workspaceId: workspaceId),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.editStaff,
        name: 'editStaff',
        pageBuilder: (context, state) {
          final extra = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : const <String, dynamic>{};
          final workspaceId = extra['workspaceId'] as String? ?? '';
          final staff = extra['staff'] as StaffModel?;
          return _buildSlidePage(
            state,
            BlocProvider<StaffBloc>(
              create: (_) => StaffBloc(),
              child: StaffFormScreen(workspaceId: workspaceId, staff: staff),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.staffDetail,
        name: 'staffDetail',
        pageBuilder: (context, state) {
          final extra = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : const <String, dynamic>{};
          final workspaceId = extra['workspaceId'] as String? ?? '';
          final staff = extra['staff'] as StaffModel;
          final initialTabIndex = extra['initialTabIndex'] as int? ?? 0;
          return _buildSlidePage(
            state,
            // Bloc tạo lazy: chỉ khi chủ trọ mở tab "Vai trò & quyền".
            MultiBlocProvider(
              providers: [
                BlocProvider<StaffRoleBloc>(
                  create: (context) =>
                      StaffRoleBloc(realtimeClient: realtimeClientOf(context)),
                ),
                BlocProvider<PermissionCatalogCubit>(
                  create: (_) => PermissionCatalogCubit()..load(),
                ),
              ],
              child: DetailStaffScreen(
                workspaceId: workspaceId,
                staff: staff,
                initialTabIndex: initialTabIndex,
              ),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.roleForm,
        name: 'roleForm',
        pageBuilder: (context, state) {
          final extra = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : const <String, dynamic>{};
          final workspaceId = extra['workspaceId'] as String? ?? '';
          final role = extra['role'] as RoleModel?;
          return _buildSlidePage(
            state,
            MultiBlocProvider(
              providers: [
                BlocProvider<RoleBloc>(create: (_) => RoleBloc()),
                BlocProvider<PermissionCatalogCubit>(
                  create: (_) => PermissionCatalogCubit()..load(),
                ),
              ],
              child: RoleFormScreen(workspaceId: workspaceId, role: role),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.roleDetail,
        name: 'roleDetail',
        pageBuilder: (context, state) {
          final extra = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : const <String, dynamic>{};
          final workspaceId = extra['workspaceId'] as String? ?? '';
          final role = extra['role'] as RoleModel;
          return _buildSlidePage(
            state,
            MultiBlocProvider(
              providers: [
                BlocProvider<RoleBloc>(create: (_) => RoleBloc()),
                BlocProvider<PermissionCatalogCubit>(
                  create: (_) => PermissionCatalogCubit()..load(),
                ),
              ],
              child: DetailRoleScreen(workspaceId: workspaceId, role: role),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.assignmentPermission,
        name: 'assignmentPermission',
        pageBuilder: (context, state) {
          final extra = state.extra as Map<String, dynamic>;
          return _buildSlidePage(
            state,
            AssignmentPermissionScreen(
              assignment: extra['assignment'] as RoleAssignmentModel,
              catalog: extra['catalog'] as List<PermissionCatalogModel>,
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.profile,
        name: 'profile',
        pageBuilder: (context, state) =>
            _buildSlidePage(state, const ProfileScreen()),
      ),
      GoRoute(
        path: AppRoutes.editProfile,
        name: 'editProfile',
        pageBuilder: (context, state) =>
            _buildSlidePage(state, const ProfileEditScreen()),
      ),
      GoRoute(
        path: AppRoutes.changePassword,
        name: 'changePassword',
        pageBuilder: (context, state) =>
            _buildSlidePage(state, const ChangePasswordScreen()),
      ),
      GoRoute(
        path: AppRoutes.notifications,
        name: 'notifications',
        pageBuilder: (context, state) => _buildSlidePage(
          state,
          BlocProvider<NotificationBloc>(
            create: (context) => NotificationBloc(
              realtimeClient: realtimeClientOf(context),
              badgeCubit: notificationBadgeCubitOf(context),
            ),
            child: const NotificationListScreen(),
          ),
        ),
      ),
      GoRoute(
        path: AppRoutes.conversation,
        name: 'conversation',
        pageBuilder: (context, state) {
          final extra = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : const <String, dynamic>{};
          return _buildSlidePage(
            state,
            BlocProvider<ConversationBloc>(
              create: (context) => ConversationBloc(
                conversationId: extra['conversationId'] as String?,
                listingId: extra['listingId'] as String?,
                workspaceId: extra['workspaceId'] as String?,
                realtimeClient: realtimeClientOf(context),
              ),
              child: const ConversationScreen(),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.internalConversation,
        name: 'internalConversation',
        pageBuilder: (context, state) {
          final extra = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : const <String, dynamic>{};
          return _buildSlidePage(
            state,
            BlocProvider<ConversationBloc>(
              create: (context) => ConversationBloc(
                conversationId: extra['conversationId'] as String? ?? '',
                internalRepository: InternalChatRepository(),
                realtimeClient: realtimeClientOf(context),
              ),
              child: const ConversationScreen(),
            ),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.chatWorkspaceConversations,
        name: 'chatWorkspaceConversations',
        pageBuilder: (context, state) {
          final extra = state.extra is Map<String, dynamic>
              ? state.extra as Map<String, dynamic>
              : const <String, dynamic>{};
          return _buildSlidePage(
            state,
            ConversationListScreen(
              workspaceId: extra['workspaceId'] as String? ?? '',
              workspaceName: extra['workspaceName'] as String?,
              initialFilter:
                  extra['filter'] as ConversationFilter? ??
                  ConversationFilter.all,
            ),
          );
        },
      ),
    ],
  );
}

final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

final GoRouter appRouter = createAppRouter(navigatorKey: rootNavigatorKey);
