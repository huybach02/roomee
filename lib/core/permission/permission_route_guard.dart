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
  AppRoutes.staffDetail: Perm.staffView,
  AppRoutes.createStaff: Perm.staffCreate,
  AppRoutes.editStaff: Perm.staffEdit,
};

/// Route chỉ chủ trọ.
const Set<String> _ownerOnlyRoutes = {AppRoutes.roleForm, AppRoutes.roleDetail};

/// Dùng trong `GoRouter.redirect`: không đủ quyền → về trang chủ + cảnh báo.
/// Chưa tải xong quyền thì cho qua (backend vẫn chặn).
String? permissionRedirect(BuildContext context, GoRouterState state) {
  final location = state.matchedLocation;
  final permission = _routePermissions[location];
  final ownerOnly = _ownerOnlyRoutes.contains(location);
  if (permission == null && !ownerOnly) return null;

  final extra = state.extra;
  final workspaceId = extra is Map<String, dynamic>
      ? extra['workspaceId'] as String?
      : null;

  final PermissionState permissions;
  try {
    permissions = context.read<PermissionCubit>().state;
  } on ProviderNotFoundException {
    return null;
  }
  if (!permissions.isLoaded) return null;

  final allowed = ownerOnly
      ? permissions.byWorkspace[workspaceId]?.isOwner ?? false
      : permissions.can(workspaceId, permission!);
  if (allowed) return null;

  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (context.mounted) {
      AppNotification.showWarning(context, t('errors.forbidden'));
    }
  });
  return AppRoutes.wrapper;
}
