import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/realtime/realtime_list_sync.dart';
import 'package:roomee/features/role/data/models/role_model.dart';
import 'package:roomee/features/role/data/role_repository.dart';
import 'package:roomee/utils/constanst.dart';

part 'role_event.dart';
part 'role_state.dart';

class RoleBloc extends Bloc<RoleEvent, RoleState> {
  final IRoleRepository _roleRepository;
  late final RealtimeListSync<RoleModel> _realtimeSync;
  Map<String, dynamic>? _lastQueryParameters;
  String? _activeWorkspaceId;

  RoleBloc({
    IRoleRepository? repository,
    IRealtimeClient? realtimeClient,
    Duration coalescerWindow = const Duration(milliseconds: 500),
  }) : _roleRepository = repository ?? RoleRepository(),
       super(const RoleInitial()) {
    on<RoleLoadEvent>(_onRoleLoadRequested);
    on<RoleLoadMoreEvent>(_onRoleLoadMoreRequested);
    on<RoleCreateEvent>(_onRoleCreateRequested);
    on<RoleUpdateEvent>(_onRoleUpdateRequested);
    on<RoleToggleStatusEvent>(_onRoleToggleStatusRequested);
    on<RoleDeleteEvent>(_onRoleDeleteRequested);
    on<RoleRealtimePatchedEvent>(_onRoleRealtimePatched);

    _realtimeSync = RealtimeListSync<RoleModel>(
      realtimeClient: realtimeClient,
      entity: RealtimeEntity.role,
      coalescerWindow: coalescerWindow,
      getId: (role) => role.id,
      getUpdatedAt: (role) => role.updatedAt,
      getSnapshot: _currentSnapshot,
      getQueryParameters: () => _lastQueryParameters,
      shouldHandle: (event) => event.workspaceId == _activeWorkspaceId,
      fetchPage: (params) => _roleRepository.getRoles(
        _activeWorkspaceId!,
        queryParameters: params,
      ),
      fetchById: (id) => _roleRepository.getRoleById(_activeWorkspaceId!, id),
      onPatch: (patch) {
        if (!isClosed) {
          add(RoleRealtimePatchedEvent(patch));
        }
      },
    );
  }

  RealtimeListSnapshot<RoleModel>? _currentSnapshot() {
    final currentState = state;
    if (isClosed || currentState is! RoleLoaded) return null;
    return RealtimeListSnapshot<RoleModel>(
      items: currentState.roles,
      total: currentState.total,
      page: currentState.page,
      totalPages: currentState.totalPages,
      hasReachedMax: currentState.hasReachedMax,
    );
  }

  Future<void> _onRoleLoadRequested(
    RoleLoadEvent event,
    Emitter<RoleState> emit,
  ) async {
    _realtimeSync.invalidate();
    _activeWorkspaceId = event.workspaceId;
    _lastQueryParameters = event.queryParameters != null
        ? Map<String, dynamic>.from(event.queryParameters!)
        : null;
    emit(const RoleLoading());
    try {
      final params = Map<String, dynamic>.from(event.queryParameters ?? {});
      params['page'] = params['page'] ?? 1;
      params['limit'] = params['limit'] ?? defaultPageSize;

      final pagination = await _roleRepository.getRoles(
        event.workspaceId,
        queryParameters: params,
      );
      emit(
        RoleLoaded(
          workspaceId: event.workspaceId,
          roles: pagination.data,
          total: pagination.total,
          page: pagination.page,
          totalPages: pagination.totalPages,
          hasReachedMax: pagination.hasReachedMax,
        ),
      );
    } on ApiException catch (e) {
      emit(RoleFailure(e.message));
    } catch (e) {
      emit(RoleFailure(e.toString()));
    }
  }

  Future<void> _onRoleLoadMoreRequested(
    RoleLoadMoreEvent event,
    Emitter<RoleState> emit,
  ) async {
    final currentState = state;
    if (currentState is! RoleLoaded ||
        currentState.workspaceId != event.workspaceId ||
        currentState.hasReachedMax ||
        currentState.isLoadingMore) {
      return;
    }

    _realtimeSync.invalidate();
    emit(currentState.copyWith(isLoadingMore: true));
    try {
      final params = Map<String, dynamic>.from(event.queryParameters ?? {});
      params['page'] = currentState.page + 1;
      params['limit'] = params['limit'] ?? defaultPageSize;

      final pagination = await _roleRepository.getRoles(
        event.workspaceId,
        queryParameters: params,
      );
      emit(
        currentState.copyWith(
          roles: [...currentState.roles, ...pagination.data],
          total: pagination.total,
          page: pagination.page,
          totalPages: pagination.totalPages,
          hasReachedMax: pagination.hasReachedMax,
          isLoadingMore: false,
        ),
      );
    } catch (_) {
      emit(currentState.copyWith(isLoadingMore: false));
    }
  }

  Future<void> _onRoleCreateRequested(
    RoleCreateEvent event,
    Emitter<RoleState> emit,
  ) async {
    emit(const RoleLoading());
    try {
      final created = await _roleRepository.createRole(
        event.workspaceId,
        event.data,
      );
      emit(RoleCreateSuccess(workspaceId: event.workspaceId, role: created));
    } on ApiException catch (e) {
      emit(RoleFailure(e.message));
    } catch (e) {
      emit(RoleFailure(e.toString()));
    }
  }

  Future<void> _onRoleUpdateRequested(
    RoleUpdateEvent event,
    Emitter<RoleState> emit,
  ) async {
    emit(const RoleLoading());
    try {
      final updated = await _roleRepository.updateRole(
        event.workspaceId,
        event.id,
        event.data,
      );
      emit(RoleUpdateSuccess(workspaceId: event.workspaceId, role: updated));
    } on ApiException catch (e) {
      emit(RoleFailure(e.message));
    } catch (e) {
      emit(RoleFailure(e.toString()));
    }
  }

  Future<void> _onRoleToggleStatusRequested(
    RoleToggleStatusEvent event,
    Emitter<RoleState> emit,
  ) async {
    final previous = state;
    final hasList = previous is RoleLoaded;
    if (!hasList) emit(const RoleLoading());

    try {
      final updated = await _roleRepository.updateRole(
        event.workspaceId,
        event.id,
        {'isActive': event.isActive, if (event.force) 'force': true},
      );
      emit(
        RoleToggleStatusSuccess(workspaceId: event.workspaceId, role: updated),
      );
      if (hasList) {
        emit(
          previous.copyWith(
            roles: previous.roles
                .map((r) => r.id == updated.id ? updated : r)
                .toList(),
          ),
        );
      }
    } on ApiException catch (e) {
      final errors = e.errors;
      if (e.statusCode == 409 &&
          errors is Map<String, dynamic> &&
          errors['code'] == 'ROLE_IN_USE') {
        final holders = errors['holders'];
        emit(
          RoleDeactivateInUse(
            workspaceId: event.workspaceId,
            id: event.id,
            holders: holders is Map<String, dynamic>
                ? RoleHoldersModel.fromJson(holders)
                : const RoleHoldersModel(),
          ),
        );
        if (hasList) emit(previous);
        return;
      }
      emit(RoleFailure(e.message));
      if (hasList) emit(previous);
    } catch (e) {
      emit(RoleFailure(e.toString()));
      if (hasList) emit(previous);
    }
  }

  Future<void> _onRoleDeleteRequested(
    RoleDeleteEvent event,
    Emitter<RoleState> emit,
  ) async {
    final previous = state;
    emit(const RoleLoading());
    try {
      final result = await _roleRepository.deleteRole(
        event.workspaceId,
        event.id,
        force: event.force,
      );
      emit(
        RoleDeleteSuccess(
          workspaceId: event.workspaceId,
          id: event.id,
          result: result,
        ),
      );
    } on ApiException catch (e) {
      final errors = e.errors;
      if (e.statusCode == 409 &&
          errors is Map<String, dynamic> &&
          errors['code'] == 'ROLE_IN_USE') {
        final holders = errors['holders'];
        emit(
          RoleDeleteInUse(
            workspaceId: event.workspaceId,
            id: event.id,
            holders: holders is Map<String, dynamic>
                ? RoleHoldersModel.fromJson(holders)
                : const RoleHoldersModel(),
          ),
        );
        if (previous is RoleLoaded) emit(previous);
        return;
      }
      emit(RoleFailure(e.message));
    } catch (e) {
      emit(RoleFailure(e.toString()));
    }
  }

  void _onRoleRealtimePatched(
    RoleRealtimePatchedEvent event,
    Emitter<RoleState> emit,
  ) {
    final currentState = state;
    if (currentState is! RoleLoaded) return;

    final next = _realtimeSync.applyPatch(
      event.patch,
      RealtimeListSnapshot<RoleModel>(
        items: currentState.roles,
        total: currentState.total,
        page: currentState.page,
        totalPages: currentState.totalPages,
        hasReachedMax: currentState.hasReachedMax,
      ),
    );
    if (next == null) return;

    emit(
      RoleLoaded(
        workspaceId: currentState.workspaceId,
        roles: next.items,
        total: next.total,
        page: next.page,
        totalPages: next.totalPages,
        hasReachedMax: next.hasReachedMax,
        isLoadingMore:
            currentState.isLoadingMore &&
            event.patch is! RealtimeReplaceSnapshot<RoleModel>,
      ),
    );
  }

  @override
  Future<void> close() {
    _realtimeSync.dispose();
    return super.close();
  }
}
