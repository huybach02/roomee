import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/permission/permission_cubit.dart';
import 'package:roomee/core/permission/permission_keys.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_notification.dart';

/// Route cần quyền tại workspace truyền qua `extra['workspaceId']`.
const Map<String, String> _routePermissions = {
  AppRoutes.roomDetail: Perm.roomView,
  AppRoutes.createRoom: Perm.roomCreate,
  AppRoutes.editRoom: Perm.roomEdit,
  AppRoutes.staff: Perm.staffView,
  AppRoutes.serviceFee: Perm.serviceFeeView,
  AppRoutes.staffDetail: Perm.staffView,
  AppRoutes.createStaff: Perm.staffCreate,
  AppRoutes.editStaff: Perm.staffEdit,
  AppRoutes.createListing: Perm.listingCreate,
  AppRoutes.editListing: Perm.listingEdit,
  AppRoutes.previewListing: Perm.listingView,
  AppRoutes.chatWorkspaceConversations: Perm.chatView,
  AppRoutes.conversation: Perm.chatView,
};

/// Route chỉ chủ trọ.
const Set<String> _ownerOnlyRoutes = {AppRoutes.roleForm, AppRoutes.roleDetail};

/// Chưa tải xong quyền thì cho qua (backend vẫn chặn).
bool _isRouteAllowed(
  String location,
  Object? extra,
  PermissionState permissions,
) {
  final permission = _routePermissions[location];
  final ownerOnly = _ownerOnlyRoutes.contains(location);
  if (permission == null && !ownerOnly) return true;
  if (!permissions.isLoaded) return true;

  final workspaceId = extra is Map<String, dynamic>
      ? extra['workspaceId'] as String?
      : null;
  // Người thuê mở cuộc trò chuyện của mình thì không kèm workspace.
  if (location == AppRoutes.conversation && workspaceId == null) return true;
  return ownerOnly
      ? permissions.byWorkspace[workspaceId]?.isOwner ?? false
      : permissions.can(workspaceId, permission!);
}

/// Dùng trong `GoRouter.redirect`: không đủ quyền → về trang chủ + cảnh báo.
String? permissionRedirect(BuildContext context, GoRouterState state) {
  final PermissionState permissions;
  try {
    permissions = context.read<PermissionCubit>().state;
  } on ProviderNotFoundException {
    return null;
  }
  if (_isRouteAllowed(state.matchedLocation, state.extra, permissions)) {
    return null;
  }

  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (context.mounted) {
      AppNotification.showWarning(context, t('errors.forbidden'));
    }
  });
  return AppRoutes.wrapper;
}

/// Quyền vừa đổi (realtime / resync) khi đang dùng app:
/// - màn đang mở không còn đủ quyền → về trang chủ + cảnh báo;
/// - workspace đang chọn không còn truy cập được → cảnh báo.
void enforcePermissionChange({
  required GoRouter router,
  required PermissionState previous,
  required PermissionState current,
  String? activeWorkspaceId,
}) {
  final routeDenied =
      router.routerDelegate.currentConfiguration.isNotEmpty &&
      !_isRouteAllowed(
        router.state.matchedLocation,
        router.state.extra,
        current,
      );
  final lostActiveWorkspace =
      activeWorkspaceId != null &&
      previous.byWorkspace.containsKey(activeWorkspaceId) &&
      !current.byWorkspace.containsKey(activeWorkspaceId);

  if (routeDenied) router.go(AppRoutes.wrapper);
  if (routeDenied || lostActiveWorkspace) {
    final context = router.routerDelegate.navigatorKey.currentContext;
    if (context != null && context.mounted) {
      AppNotification.showWarning(
        context,
        t(
          lostActiveWorkspace
              ? 'errors.workspaceAccessRevoked'
              : 'errors.forbidden',
        ),
      );
    }
  }
}
