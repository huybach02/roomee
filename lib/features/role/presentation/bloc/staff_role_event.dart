part of 'staff_role_bloc.dart';

@immutable
abstract class StaffRoleEvent {
  const StaffRoleEvent();
}

class StaffRoleLoadEvent extends StaffRoleEvent {
  final String workspaceId;
  final String staffId;

  const StaffRoleLoadEvent({required this.workspaceId, required this.staffId});
}

class StaffRoleResetEvent extends StaffRoleEvent {
  final String workspaceId;
  final String assignmentId;

  const StaffRoleResetEvent({
    required this.workspaceId,
    required this.assignmentId,
  });
}

class StaffRoleRevokeEvent extends StaffRoleEvent {
  final String workspaceId;
  final String assignmentId;

  const StaffRoleRevokeEvent({
    required this.workspaceId,
    required this.assignmentId,
  });
}
