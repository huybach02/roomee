import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/realtime/realtime_list_sync.dart';
import 'package:roomee/features/room/data/room_repository.dart';
import 'package:roomee/utils/constanst.dart';

part 'room_event.dart';
part 'room_state.dart';

class RoomBloc extends Bloc<RoomEvent, RoomState> {
  final IRoomRepository _roomRepository;
  late final RealtimeListSync<RoomModel> _realtimeSync;
  Map<String, dynamic>? _lastQueryParameters;
  String? _activeWorkspaceId;

  RoomBloc({
    IRoomRepository? repository,
    IRealtimeClient? realtimeClient,
    Duration coalescerWindow = const Duration(milliseconds: 500),
  }) : _roomRepository = repository ?? RoomRepository(),
       super(const RoomInitial()) {
    on<RoomLoadEvent>(_onRoomLoadRequested);
    on<RoomLoadMoreEvent>(_onRoomLoadMoreRequested);
    on<RoomCreateEvent>(_onRoomCreateRequested);
    on<RoomUpdateEvent>(_onRoomUpdateRequested);
    on<RoomDuplicateEvent>(_onRoomDuplicateRequested);
    on<RoomDeleteEvent>(_onRoomDeleteRequested);
    on<RoomRealtimePatchedEvent>(_onRoomRealtimePatched);

    _realtimeSync = RealtimeListSync<RoomModel>(
      realtimeClient: realtimeClient,
      entity: RealtimeEntity.room,
      coalescerWindow: coalescerWindow,
      getId: (room) => room.id,
      getUpdatedAt: (room) => room.updatedAt,
      getSnapshot: _currentSnapshot,
      getQueryParameters: () => _lastQueryParameters,
      shouldHandle: (event) => event.workspaceId == _activeWorkspaceId,
      fetchPage: (params) => _roomRepository.getRooms(
        _activeWorkspaceId!,
        queryParameters: params,
      ),
      fetchById: (id) => _roomRepository.getRoomById(_activeWorkspaceId!, id),
      onPatch: (patch) {
        if (!isClosed) {
          add(RoomRealtimePatchedEvent(patch));
        }
      },
    );
  }

  RealtimeListSnapshot<RoomModel>? _currentSnapshot() {
    final currentState = state;
    if (isClosed || currentState is! RoomLoaded) return null;
    return RealtimeListSnapshot<RoomModel>(
      items: currentState.rooms,
      total: currentState.total,
      page: currentState.page,
      totalPages: currentState.totalPages,
      hasReachedMax: currentState.hasReachedMax,
    );
  }

  Future<void> _onRoomLoadRequested(
    RoomLoadEvent event,
    Emitter<RoomState> emit,
  ) async {
    _realtimeSync.invalidate();
    _activeWorkspaceId = event.workspaceId;
    _lastQueryParameters = event.queryParameters != null
        ? Map<String, dynamic>.from(event.queryParameters!)
        : null;
    emit(const RoomLoading());
    try {
      final params = Map<String, dynamic>.from(event.queryParameters ?? {});
      params['page'] = params['page'] ?? 1;
      params['limit'] = params['limit'] ?? defaultPageSize;

      final pagination = await _roomRepository.getRooms(
        event.workspaceId,
        queryParameters: params,
      );
      emit(
        RoomLoaded(
          workspaceId: event.workspaceId,
          rooms: pagination.data,
          total: pagination.total,
          page: pagination.page,
          totalPages: pagination.totalPages,
          hasReachedMax: pagination.hasReachedMax,
          isLoadingMore: false,
        ),
      );
    } on ApiException catch (e) {
      emit(RoomFailure(e.message));
    } catch (e) {
      emit(RoomFailure(e.toString()));
    }
  }

  Future<void> _onRoomLoadMoreRequested(
    RoomLoadMoreEvent event,
    Emitter<RoomState> emit,
  ) async {
    final currentState = state;
    if (currentState is! RoomLoaded ||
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

      final pagination = await _roomRepository.getRooms(
        event.workspaceId,
        queryParameters: params,
      );
      final updatedList = List<RoomModel>.from(currentState.rooms)
        ..addAll(pagination.data);

      emit(
        currentState.copyWith(
          rooms: updatedList,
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

  Future<void> _onRoomCreateRequested(
    RoomCreateEvent event,
    Emitter<RoomState> emit,
  ) async {
    emit(const RoomLoading());
    try {
      final created = await _roomRepository.createRoom(
        event.workspaceId,
        event.data,
      );
      emit(RoomCreateSuccess(workspaceId: event.workspaceId, room: created));
    } on ApiException catch (e) {
      emit(RoomFailure(e.message));
    } catch (e) {
      emit(RoomFailure(e.toString()));
    }
  }

  Future<void> _onRoomUpdateRequested(
    RoomUpdateEvent event,
    Emitter<RoomState> emit,
  ) async {
    emit(const RoomLoading());
    try {
      final updated = await _roomRepository.updateRoom(
        event.workspaceId,
        event.id,
        event.data,
      );
      emit(RoomUpdateSuccess(workspaceId: event.workspaceId, room: updated));
    } on ApiException catch (e) {
      emit(RoomFailure(e.message));
    } catch (e) {
      emit(RoomFailure(e.toString()));
    }
  }

  Future<void> _onRoomDuplicateRequested(
    RoomDuplicateEvent event,
    Emitter<RoomState> emit,
  ) async {
    emit(const RoomLoading());
    try {
      final duplicated = await _roomRepository.duplicateRoom(
        event.workspaceId,
        event.id,
      );
      emit(
        RoomDuplicateSuccess(
          workspaceId: event.workspaceId,
          room: duplicated,
        ),
      );
    } on ApiException catch (e) {
      emit(RoomFailure(e.message));
    } catch (e) {
      emit(RoomFailure(e.toString()));
    }
  }

  Future<void> _onRoomDeleteRequested(
    RoomDeleteEvent event,
    Emitter<RoomState> emit,
  ) async {
    emit(const RoomLoading());
    try {
      await _roomRepository.deleteRoom(event.workspaceId, event.id);
      emit(RoomDeleteSuccess(workspaceId: event.workspaceId, id: event.id));
    } on ApiException catch (e) {
      emit(RoomFailure(e.message));
    } catch (e) {
      emit(RoomFailure(e.toString()));
    }
  }

  void _onRoomRealtimePatched(
    RoomRealtimePatchedEvent event,
    Emitter<RoomState> emit,
  ) {
    final currentState = state;
    if (currentState is! RoomLoaded) return;

    final next = _realtimeSync.applyPatch(
      event.patch,
      RealtimeListSnapshot<RoomModel>(
        items: currentState.rooms,
        total: currentState.total,
        page: currentState.page,
        totalPages: currentState.totalPages,
        hasReachedMax: currentState.hasReachedMax,
      ),
    );
    if (next == null) return;

    emit(
      RoomLoaded(
        workspaceId: currentState.workspaceId,
        rooms: next.items,
        total: next.total,
        page: next.page,
        totalPages: next.totalPages,
        hasReachedMax: next.hasReachedMax,
        isLoadingMore:
            currentState.isLoadingMore &&
            event.patch is! RealtimeReplaceSnapshot<RoomModel>,
      ),
    );
  }

  @override
  Future<void> close() {
    _realtimeSync.dispose();
    return super.close();
  }
}
