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
