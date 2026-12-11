import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/bloc/active_workspace/active_workspace_cubit.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/utils/constanst.dart';

extension PermissionContext on BuildContext {
  /// Người dùng hiện tại là chủ workspace [workspaceId] (hoặc ADMIN).
  /// Thiếu `AuthBloc` / `ActiveWorkspaceCubit` (vd. widget test) → `false`.
  bool isWorkspaceOwnerOf(String workspaceId) {
    try {
      final authState = read<AuthBloc>().state;
      final user = authState is Authenticated ? authState.user : null;
      if (user == null) return false;
      if (user.role == UserRole.admin) return true;
      final workspace = read<ActiveWorkspaceCubit>().state.findById(
        workspaceId,
      );
      return workspace != null && workspace.userId == user.id;
    } on ProviderNotFoundException {
      return false;
    }
  }
}
