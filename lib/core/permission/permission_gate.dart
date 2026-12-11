import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/bloc/active_workspace/active_workspace_cubit.dart';
import 'package:roomee/core/permission/permission_cubit.dart';

class PermissionGate extends StatelessWidget {
  final List<String> permissions;
  final Widget child;
  final Widget fallback;

  PermissionGate({
    super.key,
    required String permission,
    required this.child,
    this.fallback = const SizedBox.shrink(),
  }) : permissions = [permission];

  const PermissionGate.any({
    super.key,
    required this.permissions,
    required this.child,
    this.fallback = const SizedBox.shrink(),
  });

  @override
  Widget build(BuildContext context) {
    try {
      final workspaceId = context.select<ActiveWorkspaceCubit, String?>(
        (cubit) => cubit.state.activeWorkspace?.id,
      );
      final state = context.watch<PermissionCubit>().state;
      final allowed = permissions.any((key) => state.can(workspaceId, key));
      return allowed ? child : fallback;
    } on ProviderNotFoundException {
      return fallback;
    }
  }
}
