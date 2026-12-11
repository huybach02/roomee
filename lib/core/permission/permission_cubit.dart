import 'dart:async';
import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:roomee/core/permission/permission_repository.dart';
import 'package:roomee/core/permission/workspace_permission.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/realtime/refresh_coalescer.dart';

class PermissionState {
  final Map<String, WorkspacePermission> byWorkspace;

  /// Đã có dữ liệu (từ cache máy hoặc server).
  final bool isLoaded;

  const PermissionState({this.byWorkspace = const {}, this.isLoaded = false});

  factory PermissionState.fromList(List<WorkspacePermission> items) {
    return PermissionState(
      byWorkspace: {for (final item in items) item.workspaceId: item},
      isLoaded: true,
    );
  }

  bool can(String? workspaceId, String key) {
    if (workspaceId == null) return false;
    return byWorkspace[workspaceId]?.can(key) ?? false;
  }
}

/// Quyền của người dùng đăng nhập theo từng workspace (stale-while-revalidate,
/// giống `cachedUser`). Backend luôn chặn lại — đây chỉ để ẩn/hiện UI.
class PermissionCubit extends Cubit<PermissionState> {
  static const String storageKey = 'cached_permissions';

  final IPermissionRepository _repository;
  final FlutterSecureStorage _storage;
  late final RefreshCoalescer _refreshCoalescer;
  StreamSubscription<RealtimeEvent>? _realtimeSub;
  StreamSubscription<void>? _resyncSub;
  int _requestId = 0;

  PermissionCubit({
    IPermissionRepository? repository,
    FlutterSecureStorage? storage,
    IRealtimeClient? realtimeClient,
    PermissionState initialState = const PermissionState(),
    Duration coalescerWindow = const Duration(milliseconds: 500),
  }) : _repository = repository ?? PermissionRepository(),
       _storage = storage ?? const FlutterSecureStorage(),
       super(initialState) {
    // Chỉ làm tươi khi đang đăng nhập (đã có quyền); đã `clear()` thì bỏ qua.
    _refreshCoalescer = RefreshCoalescer(() async {
      if (state.isLoaded) await refresh();
    }, window: coalescerWindow);

    if (realtimeClient != null) {
      // Thin event: bất kể workspace nào, tải lại toàn bộ quyền 1 lần.
      _realtimeSub = realtimeClient
          .on(RealtimeEntity.permission)
          .listen((_) => _triggerRefresh());
      _resyncSub = realtimeClient.onResync.listen((_) => _triggerRefresh());
    }
  }

  void _triggerRefresh() {
    if (!isClosed && state.isLoaded) _refreshCoalescer.trigger();
  }

  /// Gọi khi đăng nhập: emit ngay quyền đã lưu trên máy rồi làm tươi từ server.
  Future<void> load() async {
    if (!state.isLoaded) {
      final requestId = _requestId;
      try {
        final raw = await _storage.read(key: storageKey);
        if (raw != null && !isClosed && requestId == _requestId) {
          emit(
            PermissionState.fromList(
              (jsonDecode(raw) as List)
                  .map(
                    (e) =>
                        WorkspacePermission.fromJson(e as Map<String, dynamic>),
                  )
                  .toList(),
            ),
          );
        }
      } catch (_) {}
    }
    await refresh();
  }

  /// Tải lại từ server (resume app, nhận `403`, realtime `permission` / resync).
  /// Mất mạng → giữ dữ liệu cũ.
  Future<void> refresh() async {
    final requestId = ++_requestId;
    try {
      final items = await _repository.fetchMyPermissions();
      if (isClosed || requestId != _requestId) return;
      emit(PermissionState.fromList(items));
      try {
        await _storage.write(
          key: storageKey,
          value: jsonEncode(items.map((e) => e.toJson()).toList()),
        );
      } catch (_) {}
    } catch (_) {}
  }

  /// Gọi khi đăng xuất.
  Future<void> clear() async {
    _requestId++;
    emit(const PermissionState());
    try {
      await _storage.delete(key: storageKey);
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
