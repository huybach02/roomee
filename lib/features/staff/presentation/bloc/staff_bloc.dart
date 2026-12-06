import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/realtime/realtime_list_sync.dart';
import 'package:roomee/features/staff/data/staff_repository.dart';
import 'package:roomee/utils/constanst.dart';

part 'staff_event.dart';
part 'staff_state.dart';

class StaffBloc extends Bloc<StaffEvent, StaffState> {
  final IStaffRepository _staffRepository;
  late final RealtimeListSync<StaffModel> _realtimeSync;
  Map<String, dynamic>? _lastQueryParameters;
  String? _activeWorkspaceId;

  StaffBloc({
    IStaffRepository? repository,
    IRealtimeClient? realtimeClient,
    Duration coalescerWindow = const Duration(milliseconds: 500),
  }) : _staffRepository = repository ?? StaffRepository(),
       super(const StaffInitial()) {
    on<StaffLoadEvent>(_onStaffLoadRequested);
    on<StaffLoadMoreEvent>(_onStaffLoadMoreRequested);
    on<StaffCreateEvent>(_onStaffCreateRequested);
    on<StaffUpdateEvent>(_onStaffUpdateRequested);
    on<StaffDeleteEvent>(_onStaffDeleteRequested);
    on<StaffRealtimePatchedEvent>(_onStaffRealtimePatched);

    _realtimeSync = RealtimeListSync<StaffModel>(
      realtimeClient: realtimeClient,
      entity: RealtimeEntity.staff,
      coalescerWindow: coalescerWindow,
      getId: (staff) => staff.id,
      getUpdatedAt: (staff) => staff.updatedAt,
      getSnapshot: _currentSnapshot,
      getQueryParameters: () => _lastQueryParameters,
      shouldHandle: (event) => event.workspaceId == _activeWorkspaceId,
      fetchPage: (params) => _staffRepository.getStaffs(
        _activeWorkspaceId!,
        queryParameters: params,
      ),
      fetchById: (id) => _staffRepository.getStaffById(
        _activeWorkspaceId!,
        id,
      ),
      onPatch: (patch) {
        if (!isClosed) {
          add(StaffRealtimePatchedEvent(patch));
        }
      },
    );
  }

  RealtimeListSnapshot<StaffModel>? _currentSnapshot() {
    final currentState = state;
    if (isClosed || currentState is! StaffLoaded) return null;
    return RealtimeListSnapshot<StaffModel>(
      items: currentState.staffs,
      total: currentState.total,
      page: currentState.page,
      totalPages: currentState.totalPages,
      hasReachedMax: currentState.hasReachedMax,
    );
  }

  Future<void> _onStaffLoadRequested(
    StaffLoadEvent event,
    Emitter<StaffState> emit,
  ) async {
    _realtimeSync.invalidate();
    _activeWorkspaceId = event.workspaceId;
    _lastQueryParameters = event.queryParameters != null
        ? Map<String, dynamic>.from(event.queryParameters!)
        : null;
    emit(const StaffLoading());
    try {
      final params = Map<String, dynamic>.from(event.queryParameters ?? {});
      params['page'] = params['page'] ?? 1;
      params['limit'] = params['limit'] ?? defaultPageSize;

      final pagination = await _staffRepository.getStaffs(
        event.workspaceId,
        queryParameters: params,
      );
      emit(
        StaffLoaded(
          workspaceId: event.workspaceId,
          staffs: pagination.data,
          total: pagination.total,
          page: pagination.page,
          totalPages: pagination.totalPages,
          hasReachedMax: pagination.hasReachedMax,
          isLoadingMore: false,
        ),
      );
    } on ApiException catch (e) {
      emit(StaffFailure(e.message));
    } catch (e) {
      emit(StaffFailure(e.toString()));
    }
  }

  Future<void> _onStaffLoadMoreRequested(
    StaffLoadMoreEvent event,
    Emitter<StaffState> emit,
  ) async {
    final currentState = state;
    if (currentState is! StaffLoaded ||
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

      final pagination = await _staffRepository.getStaffs(
        event.workspaceId,
        queryParameters: params,
      );
      final updatedList = List<StaffModel>.from(currentState.staffs)
        ..addAll(pagination.data);

      emit(
        currentState.copyWith(
          staffs: updatedList,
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

  Future<void> _onStaffCreateRequested(
    StaffCreateEvent event,
    Emitter<StaffState> emit,
  ) async {
    emit(const StaffLoading());
    try {
      final created = await _staffRepository.createStaff(
        event.workspaceId,
        event.data,
      );
      emit(
        StaffCreateSuccess(workspaceId: event.workspaceId, staff: created),
      );
    } on ApiException catch (e) {
      emit(StaffFailure(e.message));
    } catch (e) {
      emit(StaffFailure(e.toString()));
    }
  }

  Future<void> _onStaffUpdateRequested(
    StaffUpdateEvent event,
    Emitter<StaffState> emit,
  ) async {
    emit(const StaffLoading());
    try {
      final updated = await _staffRepository.updateStaff(
        event.workspaceId,
        event.id,
        event.data,
      );
      emit(
        StaffUpdateSuccess(workspaceId: event.workspaceId, staff: updated),
      );
    } on ApiException catch (e) {
      emit(StaffFailure(e.message));
    } catch (e) {
      emit(StaffFailure(e.toString()));
    }
  }

  Future<void> _onStaffDeleteRequested(
    StaffDeleteEvent event,
    Emitter<StaffState> emit,
  ) async {
    emit(const StaffLoading());
    try {
      await _staffRepository.deleteStaff(event.workspaceId, event.id);
      emit(StaffDeleteSuccess(workspaceId: event.workspaceId, id: event.id));
    } on ApiException catch (e) {
      emit(StaffFailure(e.message));
    } catch (e) {
      emit(StaffFailure(e.toString()));
    }
  }

  void _onStaffRealtimePatched(
    StaffRealtimePatchedEvent event,
    Emitter<StaffState> emit,
  ) {
    final currentState = state;
    if (currentState is! StaffLoaded) return;

    final next = _realtimeSync.applyPatch(
      event.patch,
      RealtimeListSnapshot<StaffModel>(
        items: currentState.staffs,
        total: currentState.total,
        page: currentState.page,
        totalPages: currentState.totalPages,
        hasReachedMax: currentState.hasReachedMax,
      ),
    );
    if (next == null) return;

    emit(
      StaffLoaded(
        workspaceId: currentState.workspaceId,
        staffs: next.items,
        total: next.total,
        page: next.page,
        totalPages: next.totalPages,
        hasReachedMax: next.hasReachedMax,
        isLoadingMore:
            currentState.isLoadingMore &&
            event.patch is! RealtimeReplaceSnapshot<StaffModel>,
      ),
    );
  }

  @override
  Future<void> close() {
    _realtimeSync.dispose();
    return super.close();
  }
}
