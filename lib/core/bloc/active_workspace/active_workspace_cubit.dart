import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/realtime/refresh_coalescer.dart';
import 'package:roomee/features/workspace/data/workspace_repository.dart';

class ActiveWorkspaceState {
  final WorkspaceModel? activeWorkspace;
  final List<WorkspaceModel> workspaces;
  final bool isLoading;
  final String? errorMessage;

  const ActiveWorkspaceState({
    this.activeWorkspace,
    this.workspaces = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  WorkspaceModel? findById(String id) {
    if (activeWorkspace?.id == id) return activeWorkspace;
    return workspaces.where((w) => w.id == id).firstOrNull;
  }

  ActiveWorkspaceState copyWith({
    WorkspaceModel? activeWorkspace,
    bool clearActiveWorkspace = false,
    List<WorkspaceModel>? workspaces,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return ActiveWorkspaceState(
      activeWorkspace: clearActiveWorkspace
          ? null
          : (activeWorkspace ?? this.activeWorkspace),
      workspaces: workspaces ?? this.workspaces,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ActiveWorkspaceState &&
          runtimeType == other.runtimeType &&
          activeWorkspace?.id == other.activeWorkspace?.id &&
          activeWorkspace?.name == other.activeWorkspace?.name &&
          activeWorkspace?.code == other.activeWorkspace?.code &&
          activeWorkspace?.icon == other.activeWorkspace?.icon &&
          activeWorkspace?.color == other.activeWorkspace?.color &&
          activeWorkspace?.status == other.activeWorkspace?.status &&
          listEquals(workspaces, other.workspaces) &&
          isLoading == other.isLoading &&
          errorMessage == other.errorMessage;

  @override
  int get hashCode => Object.hash(
    activeWorkspace?.id,
    activeWorkspace?.name,
    activeWorkspace?.code,
    activeWorkspace?.icon,
    activeWorkspace?.color,
    activeWorkspace?.status,
    Object.hashAll(workspaces),
    isLoading,
    errorMessage,
  );
}

class ActiveWorkspaceCubit extends Cubit<ActiveWorkspaceState> {
  static const String _storageKey = 'active_workspace_id';

  final IWorkspaceRepository _repository;
  final FlutterSecureStorage _storage;
  final IRealtimeClient? _realtimeClient;
  late final RefreshCoalescer _refreshCoalescer;
  StreamSubscription<RealtimeEvent>? _realtimeSub;
  StreamSubscription<void>? _resyncSub;
  bool _hasLoaded = false;
  int _generation = 0;

  ActiveWorkspaceCubit({
    IWorkspaceRepository? repository,
    FlutterSecureStorage? storage,
    this._realtimeClient,
    Duration coalescerWindow = const Duration(milliseconds: 500),
  }) : _repository = repository ?? WorkspaceRepository(),
       _storage = storage ?? const FlutterSecureStorage(),
       super(const ActiveWorkspaceState()) {
    _refreshCoalescer = RefreshCoalescer(
      () => _fetchAndResolveWorkspaces(showLoading: false),
      window: coalescerWindow,
    );

    if (_realtimeClient != null) {
      _realtimeSub = _realtimeClient
          .on(RealtimeEntity.workspace)
          .listen(_handleRealtimeEvent);
      _resyncSub = _realtimeClient.onResync.listen((_) {
        if (!isClosed && _hasLoaded) {
          _refreshCoalescer.trigger();
        }
      });
    }
  }

  Future<void> loadWorkspaces() =>
      _fetchAndResolveWorkspaces(showLoading: true);

  /// Làm mới ngầm (không hiện loading), vd. khi quyền truy cập workspace vừa đổi.
  void refreshWorkspaces() {
    if (!isClosed && _hasLoaded) _refreshCoalescer.trigger();
  }

  Future<void> _fetchAndResolveWorkspaces({required bool showLoading}) async {
    final generation = _generation;
    if (showLoading) {
      emit(state.copyWith(isLoading: true, clearError: true));
    }
    try {
      final pagination = await _repository.getWorkspaces(
        queryParameters: {'all': true, 'sort': 'createdAt:desc'},
      );
      if (isClosed || generation != _generation) return;

      _hasLoaded = true;
      final workspaces = pagination.data;

      String? savedId;
      try {
        savedId = await _storage.read(key: _storageKey);
      } catch (_) {}

      final preferredId = savedId ?? state.activeWorkspace?.id;
      WorkspaceModel? resolvedActive;
      if (preferredId != null) {
        resolvedActive = workspaces
            .where((w) => w.id == preferredId)
            .firstOrNull;
      }
      if (resolvedActive == null && workspaces.isNotEmpty) {
        resolvedActive = workspaces.first;
        try {
          await _storage.write(key: _storageKey, value: resolvedActive.id);
        } catch (_) {}
      } else if (resolvedActive == null && workspaces.isEmpty) {
        try {
          await _storage.delete(key: _storageKey);
        } catch (_) {}
      }

      if (isClosed) return;
      emit(
        state.copyWith(
          activeWorkspace: resolvedActive,
          clearActiveWorkspace: resolvedActive == null,
          workspaces: workspaces,
          isLoading: false,
          clearError: true,
        ),
      );
    } on ApiException catch (e) {
      if (showLoading && !isClosed) {
        emit(state.copyWith(isLoading: false, errorMessage: e.message));
      }
    } catch (e) {
      if (showLoading && !isClosed) {
        emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
      }
    }
  }

  Future<void> _handleRealtimeEvent(RealtimeEvent event) async {
    if (isClosed || !_hasLoaded) return;
    final generation = _generation;

    final id = event.id;
    switch (event.action) {
      case RealtimeAction.deleted:
        if (id == null) return;
        final remaining = state.workspaces.where((w) => w.id != id).toList();
        final isActiveDeleted = state.activeWorkspace?.id == id;
        if (!isActiveDeleted && remaining.length == state.workspaces.length) {
          return;
        }

        WorkspaceModel? nextActive = state.activeWorkspace;
        if (isActiveDeleted) {
          nextActive = remaining.isNotEmpty ? remaining.first : null;
          try {
            if (nextActive != null) {
              await _storage.write(key: _storageKey, value: nextActive.id);
            } else {
              await _storage.delete(key: _storageKey);
            }
          } catch (_) {}
        }

        if (isClosed || generation != _generation) return;
        emit(
          state.copyWith(
            workspaces: remaining,
            activeWorkspace: nextActive,
            clearActiveWorkspace: nextActive == null,
          ),
        );
      case RealtimeAction.updated:
        if (id == null) return;
        final existing =
            state.workspaces.where((w) => w.id == id).firstOrNull ??
            (state.activeWorkspace?.id == id ? state.activeWorkspace : null);
        if (existing == null) return;

        final incomingVersion = event.parsedVersion;
        final localUpdatedAt = existing.updatedAt?.toUtc();
        if (incomingVersion != null &&
            localUpdatedAt != null &&
            !incomingVersion.isAfter(localUpdatedAt)) {
          return;
        }

        try {
          final fresh = await _repository.getWorkspaceById(id);
          if (isClosed || generation != _generation) return;

          final updatedList = state.workspaces
              .map((w) => w.id == id ? fresh : w)
              .toList();
          final updatedActive = state.activeWorkspace?.id == id
              ? fresh
              : state.activeWorkspace;
          emit(
            state.copyWith(
              workspaces: updatedList,
              activeWorkspace: updatedActive,
            ),
          );
        } catch (_) {}
      case RealtimeAction.created:
      case RealtimeAction.bulkChanged:
        _refreshCoalescer.trigger();
    }
  }

  Future<void> selectWorkspace(WorkspaceModel workspace) async {
    emit(state.copyWith(activeWorkspace: workspace));
    try {
      await _storage.write(key: _storageKey, value: workspace.id);
    } catch (_) {}
  }

  Future<void> clear() async {
    _generation++;
    _hasLoaded = false;
    emit(const ActiveWorkspaceState());
    try {
      await _storage.delete(key: _storageKey);
    } catch (_) {}
  }

  @override
  Future<void> close() {
    _realtimeSub?.cancel();
    _resyncSub?.cancel();
    _refreshCoalescer.dispose();
    return super.close();
  }
}
