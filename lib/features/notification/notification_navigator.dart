import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/bloc/active_workspace/active_workspace_cubit.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/permission/permission_cubit.dart';
import 'package:roomee/core/push/push_service.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/screens/loading_screen.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/features/chat/presentation/screens/conversation_screen.dart';
import 'package:roomee/features/notification/data/notification_repository.dart';
import 'package:roomee/features/notification/presentation/widgets/notification_badge.dart';
import 'package:roomee/features/staff/data/staff_repository.dart';

class NotificationTarget {
  final String location;
  final Object? extra;

  const NotificationTarget(this.location, {this.extra});
}

/// Loại thông báo → màn cần mở khi bấm (được tải dữ liệu trước khi mở).
/// Loại không có ở đây thì bấm chỉ đánh dấu đã đọc.
/// Route cần quyền truyền `extra: {'workspaceId': ...}` để route guard kiểm tra.
final Map<String, Future<NotificationTarget?> Function(NotificationModel n)>
notificationRoutes = {
  'staff.created': (n) async {
    final workspaceId = n.workspace?.id;
    final staffId = n.entityId;
    if (workspaceId == null || staffId == null) return null;
    final staff = await StaffRepository().getStaffById(workspaceId, staffId);
    return NotificationTarget(
      AppRoutes.staffDetail,
      extra: {'workspaceId': workspaceId, 'staff': staff},
    );
  },
  'chat.mention': _openConversation,
  'chat.message': _openConversation,
  'chat.internal': _openInternalConversation,
  'chat.internalMention': _openInternalConversation,
};

/// Thông báo gửi cho người thuê không kèm workspace.
Future<NotificationTarget?> _openConversation(NotificationModel n) async {
  final conversationId = n.entityId;
  if (conversationId == null) return null;
  return NotificationTarget(
    AppRoutes.conversation,
    extra: <String, dynamic>{
      'conversationId': conversationId,
      'workspaceId': ?n.workspace?.id,
    },
  );
}

Future<NotificationTarget?> _openInternalConversation(
  NotificationModel n,
) async {
  final conversationId = n.entityId;
  if (conversationId == null) return null;
  return NotificationTarget(
    AppRoutes.internalConversation,
    extra: <String, dynamic>{'conversationId': conversationId},
  );
}

abstract final class NotificationNavigator {
  /// Mở màn của thông báo: kiểm tra quyền vào workspace, tải dữ liệu,
  /// chuyển workspace nếu khác rồi điều hướng.
  static Future<void> open(
    BuildContext context,
    NotificationModel notification,
  ) async {
    final buildTarget = notificationRoutes[notification.type];
    if (buildTarget == null) return;
    if (ConversationScreen.isShowing(notification.entityId)) return;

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
    }

    final NotificationTarget? target;
    LoadingScreen.show(context);
    try {
      target = await buildTarget(notification);
    } on ApiException catch (e) {
      if (context.mounted) {
        LoadingScreen.hide(context);
        AppNotification.showError(context, e.message);
      }
      return;
    }
    if (!context.mounted) return;
    LoadingScreen.hide(context);
    if (target == null) return;

    if (workspace != null) {
      final workspaceCubit = context.read<ActiveWorkspaceCubit>();
      final model = workspaceCubit.state.findById(workspace.id);
      if (model != null &&
          workspaceCubit.state.activeWorkspace?.id != model.id) {
        await workspaceCubit.selectWorkspace(model);
      }
    }

    if (!context.mounted) return;
    context.push(target.location, extra: target.extra);
  }

  /// Mở màn từ push notification (type lạ hoặc chưa có route → mở danh sách thông báo).
  static Future<void> openFromPush(
    BuildContext context,
    PushPayload payload, {
    INotificationRepository? repository,
  }) async {
    final notificationId = payload.notificationId;
    if (notificationId != null && notificationId.isNotEmpty) {
      final badgeCubit = notificationBadgeCubitOf(context);
      final repo = repository ?? NotificationRepository();
      // Đánh dấu đã đọc song song, không chặn điều hướng.
      repo
          .markRead(notificationId)
          .then((unreadCount) => badgeCubit?.setCount(unreadCount))
          .catchError((_) {});
    }

    if (!notificationRoutes.containsKey(payload.type)) {
      if (!context.mounted) return;
      final currentPath = GoRouter.of(context)
          .routeInformationProvider
          .value
          .uri
          .path;
      if (currentPath != AppRoutes.notifications) {
        context.push(AppRoutes.notifications);
      }
      return;
    }

    final workspaceId = payload.workspaceId;
    final notification = NotificationModel(
      id: notificationId ?? '',
      type: payload.type,
      title: '',
      body: '',
      entityId: payload.entityId,
      workspace: workspaceId != null && workspaceId.isNotEmpty
          ? NotificationWorkspaceModel(id: workspaceId, name: '', code: '')
          : null,
    );
    await open(context, notification);
  }
}
