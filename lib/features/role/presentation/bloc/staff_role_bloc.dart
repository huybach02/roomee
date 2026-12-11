import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/features/role/data/models/role_assignment_model.dart';
import 'package:roomee/features/role/data/role_assignment_repository.dart';

part 'staff_role_event.dart';
part 'staff_role_state.dart';

/// Dữ liệu tab "Vai trò & quyền" của 1 nhân sự.
class StaffRoleBloc extends Bloc<StaffRoleEvent, StaffRoleState> {
  final IRoleAssignmentRepository _repository;

  StaffRoleBloc({IRoleAssignmentRepository? repository})
    : _repository = repository ?? RoleAssignmentRepository(),
      super(const StaffRoleInitial()) {
    on<StaffRoleLoadEvent>(_onLoad);
    on<StaffRoleResetEvent>(_onReset);
  }

  String? _workspaceId;
  String? _staffId;

  Future<void> _onLoad(
    StaffRoleLoadEvent event,
    Emitter<StaffRoleState> emit,
  ) async {
    _workspaceId = event.workspaceId;
    _staffId = event.staffId;
    // Kéo làm mới: giữ dữ liệu cũ trên màn hình, không hiện spinner toàn tab.
    if (state is! StaffRoleLoaded) emit(const StaffRoleLoading());
    try {
      final data = await _repository.getStaffRoleAssignments(
        event.workspaceId,
        event.staffId,
      );
      emit(StaffRoleLoaded(data));
    } on ApiException catch (e) {
      emit(StaffRoleFailure(e.message));
    } catch (e) {
      emit(StaffRoleFailure(e.toString()));
    }
  }

  Future<void> _onReset(
    StaffRoleResetEvent event,
    Emitter<StaffRoleState> emit,
  ) async {
    final current = state;
    if (current is! StaffRoleLoaded) return;
    emit(StaffRoleActionInProgress(current.data));
    try {
      await _repository.resetToRole(event.workspaceId, event.assignmentId);
      final data = await _repository.getStaffRoleAssignments(
        _workspaceId!,
        _staffId!,
      );
      emit(StaffRoleActionSuccess(data, t('roleAssignmentResetSuccess')));
    } on ApiException catch (e) {
      emit(StaffRoleActionFailure(current.data, e.message));
    } catch (e) {
      emit(StaffRoleActionFailure(current.data, e.toString()));
    }
  }
}
