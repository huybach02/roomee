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

class StaffRoleActionInProgress extends StaffRoleLoaded {
  const StaffRoleActionInProgress(super.data);
}

class StaffRoleActionSuccess extends StaffRoleLoaded {
  final String message;

  const StaffRoleActionSuccess(super.data, this.message);
}

class StaffRoleActionFailure extends StaffRoleLoaded {
  final String message;

  const StaffRoleActionFailure(super.data, this.message);
}
