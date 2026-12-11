part of 'staff_role_bloc.dart';

@immutable
abstract class StaffRoleState {
  const StaffRoleState();
}

class StaffRoleInitial extends StaffRoleState {
  const StaffRoleInitial();
}

class StaffRoleLoading extends StaffRoleState {
  const StaffRoleLoading();
}

class StaffRoleLoaded extends StaffRoleState {
  final StaffRoleAssignmentsModel data;

  const StaffRoleLoaded(this.data);
}

class StaffRoleFailure extends StaffRoleState {
  final String message;

  const StaffRoleFailure(this.message);
}
