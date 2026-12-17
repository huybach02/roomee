import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/bloc/active_workspace/active_workspace_cubit.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/permission/permission_cubit.dart';
import 'package:roomee/core/widgets/app_notification.dart';

class NotificationTarget {
  final String location;
  final Object? extra;

  const NotificationTarget(this.location, {this.extra});
}

/// Loại thông báo → màn cần mở khi bấm. Loại không có ở đây thì bấm chỉ đánh dấu đã đọc.
/// Route cần quyền truyền `extra: {'workspaceId': ...}` để route guard kiểm tra.
final Map<String, NotificationTarget? Function(NotificationModel n)>
notificationRoutes = {};

abstract final class NotificationNavigator {
  /// Mở màn của thông báo: kiểm tra quyền vào workspace, chuyển workspace nếu khác rồi điều hướng.
  static Future<void> open(
    BuildContext context,
    NotificationModel notification,
  ) async {
    final target = notificationRoutes[notification.type]?.call(notification);
    if (target == null) return;

    final workspace = notification.workspace;
    if (workspace != null) {
      final permissions = context.read<PermissionCubit>().state;
      final noAccess =
          workspace.isDeleted ||
          (permissions.isLoaded &&
              !permissions.byWorkspace.containsKey(workspace.id));
      if (noAccess) {
        AppNotification.showWarning(
          context,
          t('notificationWorkspaceNoAccess'),
        );
        return;
      }

      final workspaceCubit = context.read<ActiveWorkspaceCubit>();
      final model = workspaceCubit.state.findById(workspace.id);
      if (model != null && workspaceCubit.state.activeWorkspace?.id != model.id) {
        await workspaceCubit.selectWorkspace(model);
      }
    }

    if (!context.mounted) return;
    context.push(target.location, extra: target.extra);
  }
}
