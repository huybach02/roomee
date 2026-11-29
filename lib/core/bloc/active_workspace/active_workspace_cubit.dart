import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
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

  ActiveWorkspaceCubit({
    IWorkspaceRepository? repository,
    FlutterSecureStorage? storage,
  })  : _repository = repository ?? WorkspaceRepository(),
        _storage = storage ?? const FlutterSecureStorage(),
        super(const ActiveWorkspaceState());

  Future<void> loadWorkspaces() async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      final pagination = await _repository.getWorkspaces(
        queryParameters: {'all': true, 'sort': 'createdAt:desc'},
      );
      final workspaces = pagination.data;

      String? savedId;
      try {
        savedId = await _storage.read(key: _storageKey);
      } catch (_) {}

      final preferredId = savedId ?? state.activeWorkspace?.id;
      WorkspaceModel? resolvedActive;
      if (preferredId != null) {
        resolvedActive =
            workspaces.where((w) => w.id == preferredId).firstOrNull;
      }
      if (resolvedActive == null && workspaces.isNotEmpty) {
        resolvedActive = workspaces.first;
        try {
          await _storage.write(key: _storageKey, value: resolvedActive.id);
        } catch (_) {}
      }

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
      emit(state.copyWith(isLoading: false, errorMessage: e.message));
    } catch (e) {
      emit(state.copyWith(isLoading: false, errorMessage: e.toString()));
    }
  }

  Future<void> selectWorkspace(WorkspaceModel workspace) async {
    emit(state.copyWith(activeWorkspace: workspace));
    try {
      await _storage.write(key: _storageKey, value: workspace.id);
    } catch (_) {}
  }

  Future<void> clear() async {
    emit(const ActiveWorkspaceState());
    try {
      await _storage.delete(key: _storageKey);
    } catch (_) {}
  }
}
