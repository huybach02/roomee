import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/realtime/realtime_list_sync.dart';
import 'package:roomee/features/workspace/data/workspace_repository.dart';
import 'package:roomee/utils/constanst.dart';

part 'workspace_event.dart';
part 'workspace_state.dart';

class WorkspaceBloc extends Bloc<WorkspaceEvent, WorkspaceState> {
  final IWorkspaceRepository _workspaceRepository;
  late final RealtimeListSync<WorkspaceModel> _realtimeSync;
  Map<String, dynamic>? _lastQueryParameters;

  WorkspaceBloc({
    IWorkspaceRepository? repository,
    IRealtimeClient? realtimeClient,
    Duration coalescerWindow = const Duration(milliseconds: 500),
  })  : _workspaceRepository = repository ?? WorkspaceRepository(),
        super(const WorkspaceInitial()) {
    on<WorkspaceLoadEvent>(_onWorkspaceLoadRequested);
    on<WorkspaceLoadMoreEvent>(_onWorkspaceLoadMoreRequested);
    on<WorkspaceCreateEvent>(_onWorkspaceCreateRequested);
    on<WorkspaceUpdateEvent>(_onWorkspaceUpdateRequested);
    on<WorkspaceDeleteEvent>(_onWorkspaceDeleteRequested);
    on<WorkspaceToggleStatusEvent>(_onWorkspaceToggleStatusRequested);
    on<WorkspaceRealtimePatchedEvent>(_onWorkspaceRealtimePatched);

    _realtimeSync = RealtimeListSync<WorkspaceModel>(
      realtimeClient: realtimeClient,
      entity: RealtimeEntity.workspace,
      coalescerWindow: coalescerWindow,
      getId: (w) => w.id,
      getUpdatedAt: (w) => w.updatedAt,
      getSnapshot: _currentSnapshot,
      getQueryParameters: () => _lastQueryParameters,
      fetchPage: (params) =>
          _workspaceRepository.getWorkspaces(queryParameters: params),
      fetchById: _workspaceRepository.getWorkspaceById,
      onPatch: (patch) {
        if (!isClosed) {
          add(WorkspaceRealtimePatchedEvent(patch));
        }
      },
    );
  }

  RealtimeListSnapshot<WorkspaceModel>? _currentSnapshot() {
    final currentState = state;
    if (isClosed || currentState is! WorkspaceLoaded) return null;
    return RealtimeListSnapshot<WorkspaceModel>(
      items: currentState.workspaces,
      total: currentState.total,
      page: currentState.page,
      totalPages: currentState.totalPages,
      hasReachedMax: currentState.hasReachedMax,
    );
  }

  Future<void> _onWorkspaceLoadRequested(
    WorkspaceLoadEvent event,
    Emitter<WorkspaceState> emit,
  ) async {
    _realtimeSync.invalidate();
    _lastQueryParameters = event.queryParameters != null
        ? Map<String, dynamic>.from(event.queryParameters!)
        : null;
    emit(const WorkspaceLoading());
    try {
      final params = Map<String, dynamic>.from(event.queryParameters ?? {});
      params['page'] = params['page'] ?? 1;
      params['limit'] = params['limit'] ?? defaultPageSize;

      final pagination = await _workspaceRepository.getWorkspaces(
        queryParameters: params,
      );
      emit(WorkspaceLoaded(
        workspaces: pagination.data,
        total: pagination.total,
        page: pagination.page,
        totalPages: pagination.totalPages,
        hasReachedMax: pagination.hasReachedMax,
        isLoadingMore: false,
      ));
    } on ApiException catch (e) {
      emit(WorkspaceFailure(e.message));
    } catch (e) {
      emit(WorkspaceFailure(e.toString()));
    }
  }

  Future<void> _onWorkspaceLoadMoreRequested(
    WorkspaceLoadMoreEvent event,
    Emitter<WorkspaceState> emit,
  ) async {
    final currentState = state;
    if (currentState is! WorkspaceLoaded ||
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

      final pagination = await _workspaceRepository.getWorkspaces(
        queryParameters: params,
      );
      final updatedList = List<WorkspaceModel>.from(currentState.workspaces)
        ..addAll(pagination.data);

      emit(currentState.copyWith(
        workspaces: updatedList,
        total: pagination.total,
        page: pagination.page,
        totalPages: pagination.totalPages,
        hasReachedMax: pagination.hasReachedMax,
        isLoadingMore: false,
      ));
    } catch (_) {
      emit(currentState.copyWith(isLoadingMore: false));
    }
  }

  Future<void> _onWorkspaceCreateRequested(
    WorkspaceCreateEvent event,
    Emitter<WorkspaceState> emit,
  ) async {
    emit(const WorkspaceLoading());
    try {
      final created = await _workspaceRepository.createWorkspace(event.data);
      emit(WorkspaceCreateSuccess(created));
    } on ApiException catch (e) {
      emit(WorkspaceFailure(e.message));
    } catch (e) {
      emit(WorkspaceFailure(e.toString()));
    }
  }

  Future<void> _onWorkspaceUpdateRequested(
    WorkspaceUpdateEvent event,
    Emitter<WorkspaceState> emit,
  ) async {
    emit(const WorkspaceLoading());
    try {
      final updated = await _workspaceRepository.updateWorkspace(
        event.id,
        event.data,
      );
      emit(WorkspaceUpdateSuccess(updated));
    } on ApiException catch (e) {
      emit(WorkspaceFailure(e.message));
    } catch (e) {
      emit(WorkspaceFailure(e.toString()));
    }
  }

  Future<void> _onWorkspaceDeleteRequested(
    WorkspaceDeleteEvent event,
    Emitter<WorkspaceState> emit,
  ) async {
    emit(const WorkspaceLoading());
    try {
      await _workspaceRepository.deleteWorkspace(event.id);
      emit(WorkspaceDeleteSuccess(event.id));
    } on ApiException catch (e) {
      emit(WorkspaceFailure(e.message));
    } catch (e) {
      emit(WorkspaceFailure(e.toString()));
    }
  }

  Future<void> _onWorkspaceToggleStatusRequested(
    WorkspaceToggleStatusEvent event,
    Emitter<WorkspaceState> emit,
  ) async {
    if (state is! WorkspaceLoaded) return;
    final currentState = state as WorkspaceLoaded;
    final currentWorkspaces = currentState.workspaces;

    emit(
      currentState.copyWith(
        workspaces: currentWorkspaces.map((ws) {
          return ws.id == event.id ? ws.copyWith(status: event.status) : ws;
        }).toList(),
      ),
    );

    try {
      await _workspaceRepository.updateWorkspace(event.id, {
        'status': event.status,
      });
    } on ApiException catch (e) {
      emit(currentState);
      emit(WorkspaceFailure(e.message));
    } catch (e) {
      emit(currentState);
      emit(WorkspaceFailure(e.toString()));
    }
  }

  void _onWorkspaceRealtimePatched(
    WorkspaceRealtimePatchedEvent event,
    Emitter<WorkspaceState> emit,
  ) {
    final currentState = state;
    if (currentState is! WorkspaceLoaded) return;

    final next = _realtimeSync.applyPatch(
      event.patch,
      RealtimeListSnapshot<WorkspaceModel>(
        items: currentState.workspaces,
        total: currentState.total,
        page: currentState.page,
        totalPages: currentState.totalPages,
        hasReachedMax: currentState.hasReachedMax,
      ),
    );
    if (next == null) return;

    emit(WorkspaceLoaded(
      workspaces: next.items,
      total: next.total,
      page: next.page,
      totalPages: next.totalPages,
      hasReachedMax: next.hasReachedMax,
      isLoadingMore: currentState.isLoadingMore &&
          event.patch is! RealtimeReplaceSnapshot<WorkspaceModel>,
    ));
  }

  @override
  Future<void> close() {
    _realtimeSync.dispose();
    return super.close();
  }
}
