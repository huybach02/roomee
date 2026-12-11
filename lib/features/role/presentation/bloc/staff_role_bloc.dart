import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/realtime/refresh_coalescer.dart';
import 'package:roomee/features/role/data/models/role_assignment_model.dart';
import 'package:roomee/features/role/data/role_assignment_repository.dart';

part 'staff_role_event.dart';
part 'staff_role_state.dart';

/// Dữ liệu tab "Vai trò & quyền" của 1 nhân sự.
class StaffRoleBloc extends Bloc<StaffRoleEvent, StaffRoleState> {
  final IRoleAssignmentRepository _repository;
  late final RefreshCoalescer _refreshCoalescer;
  final List<StreamSubscription<void>> _subscriptions = [];

  StaffRoleBloc({
    IRoleAssignmentRepository? repository,
    IRealtimeClient? realtimeClient,
    Duration coalescerWindow = const Duration(milliseconds: 500),
  }) : _repository = repository ?? RoleAssignmentRepository(),
       super(const StaffRoleInitial()) {
    on<StaffRoleLoadEvent>(_onLoad);
    on<StaffRoleResetEvent>(_onReset);
    on<StaffRoleRevokeEvent>(_onRevoke);

    _refreshCoalescer = RefreshCoalescer(
      () async => _reloadSilently(),
      window: coalescerWindow,
    );
    if (realtimeClient != null) {
      // Vai trò (sửa / xoá / vai trò tạm bắt đầu – hết hạn) hoặc quyền đổi → tải lại tab.
      _subscriptions.addAll([
        realtimeClient
            .on(RealtimeEntity.role)
            .listen((_) => _refreshCoalescer.trigger()),
        realtimeClient
            .on(RealtimeEntity.permission)
            .listen((_) => _refreshCoalescer.trigger()),
        realtimeClient.onResync.listen((_) => _refreshCoalescer.trigger()),
      ]);
    }
  }

  String? _workspaceId;
  String? _staffId;

  /// Chỉ khi tab đã có dữ liệu và không đang chạy thao tác (khôi phục / thu hồi).
  void _reloadSilently() {
    final current = state;
    if (isClosed ||
        _workspaceId == null ||
        _staffId == null ||
        current is! StaffRoleLoaded ||
        current is StaffRoleActionInProgress) {
      return;
    }
    add(StaffRoleLoadEvent(workspaceId: _workspaceId!, staffId: _staffId!));
  }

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
  ) => _runAction(
    emit,
    () => _repository.resetToRole(event.workspaceId, event.assignmentId),
    t('roleAssignmentResetSuccess'),
  );

  Future<void> _onRevoke(
    StaffRoleRevokeEvent event,
    Emitter<StaffRoleState> emit,
  ) => _runAction(
    emit,
    () => _repository.revoke(event.workspaceId, event.assignmentId),
    t('roleAssignmentRevokeSuccess'),
  );

  Future<void> _runAction(
    Emitter<StaffRoleState> emit,
    Future<void> Function() action,
    String successMessage,
  ) async {
    final current = state;
    if (current is! StaffRoleLoaded) return;
    emit(StaffRoleActionInProgress(current.data));
    try {
      await action();
      final data = await _repository.getStaffRoleAssignments(
        _workspaceId!,
        _staffId!,
      );
      emit(StaffRoleActionSuccess(data, successMessage));
    } on ApiException catch (e) {
      emit(StaffRoleActionFailure(current.data, e.message));
    } catch (e) {
      emit(StaffRoleActionFailure(current.data, e.toString()));
    }
  }

  @override
  Future<void> close() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _refreshCoalescer.dispose();
    return super.close();
  }
}
