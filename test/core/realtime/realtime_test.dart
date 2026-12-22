import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/bloc/active_workspace/active_workspace_cubit.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/realtime/realtime_list_sync.dart';
import 'package:roomee/core/realtime/refresh_coalescer.dart';
import 'package:roomee/features/workspace/data/workspace_repository.dart';
import 'package:roomee/features/workspace/presentation/bloc/workspace_bloc.dart';
import 'package:roomee/utils/constanst.dart';

class _FakeRealtimeClient implements IRealtimeClient {
  final StreamController<RealtimeEvent> _events =
      StreamController<RealtimeEvent>.broadcast();
  final StreamController<void> _resyncs = StreamController<void>.broadcast();

  bool connected = false;

  @override
  bool get isConnected => connected;

  @override
  String? get socketId => connected ? 'fake-socket-1' : null;

  @override
  Future<void> connect() async {
    connected = true;
  }

  @override
  void disconnect() {
    connected = false;
  }

  @override
  Stream<RealtimeEvent> on(String entity) =>
      _events.stream.where((e) => e.entity == entity);

  @override
  Stream<void> get onResync => _resyncs.stream;

  void emitEvent(RealtimeEvent event) => _events.add(event);

  void emitResync() => _resyncs.add(null);

  @override
  void dispose() {
    _events.close();
    _resyncs.close();
  }
}

class _FakeWorkspaceRepository implements IWorkspaceRepository {
  List<WorkspaceModel> items;
  int getWorkspacesCalls = 0;
  int getByIdCalls = 0;
  Map<String, dynamic>? lastQueryParameters;
  final List<Map<String, dynamic>> queryHistory = [];

  _FakeWorkspaceRepository(this.items);

  @override
  Future<PaginationModel<WorkspaceModel>> getWorkspaces({
    Map<String, dynamic>? queryParameters,
  }) async {
    getWorkspacesCalls++;
    final params = Map<String, dynamic>.from(queryParameters ?? const {});
    lastQueryParameters = params;
    queryHistory.add(params);

    final all = params['all'] == true;
    if (all) {
      return PaginationModel<WorkspaceModel>(
        data: List<WorkspaceModel>.from(items),
        total: items.length,
        page: 1,
        limit: items.length,
        totalPages: 1,
      );
    }

    final page = (params['page'] as num?)?.toInt() ?? 1;
    final limit = ((params['limit'] as num?)?.toInt() ?? 20).clamp(1, 100);
    final start = (page - 1) * limit;
    final slice = start >= items.length
        ? <WorkspaceModel>[]
        : items.sublist(start, (start + limit).clamp(0, items.length));
    final totalPages = items.isEmpty ? 1 : (items.length / limit).ceil();

    return PaginationModel<WorkspaceModel>(
      data: slice,
      total: items.length,
      page: page,
      limit: limit,
      totalPages: totalPages,
    );
  }

  @override
  Future<WorkspaceModel> getWorkspaceById(String id) async {
    getByIdCalls++;
    return items.firstWhere((w) => w.id == id);
  }

  @override
  Future<WorkspaceModel> createWorkspace(Map<String, dynamic> data) =>
      throw UnimplementedError();

  @override
  Future<WorkspaceModel> updateWorkspace(String id, Map<String, dynamic> data) =>
      throw UnimplementedError();

  @override
  Future<void> deleteWorkspace(String id) => throw UnimplementedError();
}

WorkspaceModel _makeWorkspace({
  required String id,
  required String name,
  DateTime? updatedAt,
}) {
  return WorkspaceModel(
    id: id,
    userId: 'user-1',
    type: WorkspaceType.rentedRoom,
    name: name,
    code: 'CODE$id',
    area: 100,
    numberOfRooms: 5,
    provinceId: 1,
    wardId: 10,
    address: '123 Street',
    contactName: 'Owner',
    contactPhone: '0901234567',
    updatedAt: updatedAt,
  );
}

class _MutableTokenStorage extends FlutterSecureStorage {
  String token;
  _MutableTokenStorage(this.token);

  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async => token;
}

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });

  group('RefreshCoalescer', () {
    test('20 rapid triggers coalesce into 1 fetch', () async {
      int fetchCount = 0;
      final coalescer = RefreshCoalescer(
        () async {
          fetchCount++;
        },
        window: const Duration(milliseconds: 30),
      );

      for (int i = 0; i < 20; i++) {
        coalescer.trigger();
      }

      await Future<void>.delayed(const Duration(milliseconds: 80));
      expect(fetchCount, 1);
      coalescer.dispose();
    });

    test('trigger while fetch is in-flight runs exactly 1 trailing fetch', () async {
      int fetchCount = 0;
      final firstFetchStarted = Completer<void>();
      final allowFirstFinish = Completer<void>();

      final coalescer = RefreshCoalescer(
        () async {
          fetchCount++;
          if (fetchCount == 1) {
            firstFetchStarted.complete();
            await allowFirstFinish.future;
          }
        },
        window: const Duration(milliseconds: 20),
      );

      coalescer.trigger();
      await firstFetchStarted.future;

      // Trigger nhiều lần khi request 1 đang chạy
      coalescer.trigger();
      coalescer.trigger();
      coalescer.trigger();

      allowFirstFinish.complete();
      await Future<void>.delayed(const Duration(milliseconds: 80));

      expect(fetchCount, 2);
      coalescer.dispose();
    });

    test('does not starve on separate bursts and dispose cancels pending timer', () async {
      int fetchCount = 0;
      final coalescer = RefreshCoalescer(
        () async {
          fetchCount++;
        },
        window: const Duration(milliseconds: 25),
      );

      coalescer.trigger();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(fetchCount, 1);

      coalescer.trigger();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(fetchCount, 2);

      coalescer.trigger();
      coalescer.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(fetchCount, 2);
    });
  });

  test('bắt tay bị từ chối thì tự nối lại bằng token mới và báo tải bù', () async {
    final storage = _MutableTokenStorage('cu');
    final tokens = <String>[];
    // Server socket.io tối giản: chỉ nhận token 'moi'.
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.transform(WebSocketTransformer()).listen((ws) {
      ws.add('0{"sid":"e","upgrades":[],"pingInterval":25000,"pingTimeout":20000}');
      ws.listen((data) {
        if (data is! String || !data.startsWith('40')) return;
        final token = (jsonDecode(data.substring(2)) as Map)['token'] as String;
        tokens.add(token);
        ws.add(token == 'moi' ? '40{"sid":"s"}' : '44{"message":"UNAUTHORIZED"}');
      });
    });

    var authErrors = 0;
    final client = RealtimeClient(
      baseUrl: 'http://127.0.0.1:${server.port}',
      storage: storage,
      onAuthError: () {
        authErrors++;
        storage.token = 'moi';
      },
    );
    addTearDown(client.dispose);
    final resynced = client.onResync.first;
    await client.connect();

    await resynced.timeout(const Duration(seconds: 6));
    expect(tokens, ['cu', 'moi']);
    expect(authErrors, 1);
    expect(client.isConnected, isTrue);
  });

  group('WorkspaceBloc realtime', () {
    test('skips realtime events when not in WorkspaceLoaded state', () async {
      final rt = _FakeRealtimeClient();
      final repo = _FakeWorkspaceRepository([
        _makeWorkspace(id: '1', name: 'WS 1'),
      ]);
      final bloc = WorkspaceBloc(
        repository: repo,
        realtimeClient: rt,
        coalescerWindow: const Duration(milliseconds: 20),
      );

      rt.emitEvent(const RealtimeEvent(
        entity: RealtimeEntity.workspace,
        action: RealtimeAction.created,
        id: '2',
      ));
      rt.emitResync();

      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(repo.getWorkspacesCalls, 0);
      expect(bloc.state, isA<WorkspaceInitial>());

      await bloc.close();
      rt.dispose();
    });

    test('handles deleted locally, updated with newer version, and created via coalescer', () async {
      final t1 = DateTime.utc(2026, 12, 1, 10, 0, 0);
      final t2 = DateTime.utc(2026, 12, 1, 10, 5, 0);
      final rt = _FakeRealtimeClient();
      final repo = _FakeWorkspaceRepository([
        _makeWorkspace(id: '1', name: 'WS 1', updatedAt: t1),
        _makeWorkspace(id: '2', name: 'WS 2', updatedAt: t1),
      ]);
      final bloc = WorkspaceBloc(
        repository: repo,
        realtimeClient: rt,
        coalescerWindow: const Duration(milliseconds: 20),
      );

      bloc.add(const WorkspaceLoadEvent(queryParameters: {'search': 'WS'}));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(bloc.state, isA<WorkspaceLoaded>());
      expect(repo.getWorkspacesCalls, 1);

      // 1. Updated với version KHÔNG mới hơn -> bỏ qua không gọi API
      rt.emitEvent(RealtimeEvent(
        entity: RealtimeEntity.workspace,
        action: RealtimeAction.updated,
        id: '1',
        version: t1.toIso8601String(),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(repo.getByIdCalls, 0);

      // 2. Updated với version mới hơn -> gọi getWorkspaceById & cập nhật item
      repo.items[0] = _makeWorkspace(id: '1', name: 'WS 1 Updated', updatedAt: t2);
      rt.emitEvent(RealtimeEvent(
        entity: RealtimeEntity.workspace,
        action: RealtimeAction.updated,
        id: '1',
        version: t2.toIso8601String(),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(repo.getByIdCalls, 1);
      expect((bloc.state as WorkspaceLoaded).workspaces.first.name, 'WS 1 Updated');

      // 3. Deleted -> xóa local ngay, không gọi thêm API
      rt.emitEvent(const RealtimeEvent(
        entity: RealtimeEntity.workspace,
        action: RealtimeAction.deleted,
        id: '2',
      ));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final loadedAfterDelete = bloc.state as WorkspaceLoaded;
      expect(loadedAfterDelete.workspaces.map((w) => w.id).toList(), ['1']);
      expect(loadedAfterDelete.total, 1);

      // 4. Created -> silent refresh giữ nguyên queryParameters
      repo.items = [
        _makeWorkspace(id: '3', name: 'WS 3', updatedAt: t2),
        _makeWorkspace(id: '1', name: 'WS 1 Updated', updatedAt: t2),
      ];
      rt.emitEvent(const RealtimeEvent(
        entity: RealtimeEntity.workspace,
        action: RealtimeAction.created,
        id: '3',
      ));
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(repo.getWorkspacesCalls, 2);
      expect(repo.lastQueryParameters?['search'], 'WS');
      expect((bloc.state as WorkspaceLoaded).workspaces.length, 2);

      await bloc.close();
      rt.dispose();
    });

    test('silent refresh preserves loaded pages <= 100 in 1 request and > 100 in chunks of 100', () async {
      final rt = _FakeRealtimeClient();
      final items = List.generate(
        130,
        (i) => _makeWorkspace(id: '${i + 1}', name: 'WS ${i + 1}'),
      );
      final repo = _FakeWorkspaceRepository(items);
      final bloc = WorkspaceBloc(
        repository: repo,
        realtimeClient: rt,
        coalescerWindow: const Duration(milliseconds: 20),
      );

      // Load trang 1 + load more trang 2 (40 items <= 100)
      bloc.add(const WorkspaceLoadEvent(queryParameters: {'search': 'WS'}));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      bloc.add(const WorkspaceLoadMoreEvent(queryParameters: {'search': 'WS'}));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect((bloc.state as WorkspaceLoaded).page, 2);
      expect((bloc.state as WorkspaceLoaded).workspaces.length, 40);

      repo.queryHistory.clear();
      rt.emitEvent(const RealtimeEvent(
        entity: RealtimeEntity.workspace,
        action: RealtimeAction.created,
        id: 'new-1',
      ));
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(repo.queryHistory.length, 1);
      expect(repo.queryHistory.first['page'], 1);
      expect(repo.queryHistory.first['limit'], 40);
      expect(repo.queryHistory.first['search'], 'WS');
      final after2Pages = bloc.state as WorkspaceLoaded;
      expect(after2Pages.page, 2);
      expect(after2Pages.workspaces.length, 40);
      expect(after2Pages.totalPages, 7);
      expect(after2Pages.hasReachedMax, isFalse);

      // Load more tới trang 6 (120 items > 100)
      for (int p = 3; p <= 6; p++) {
        bloc.add(const WorkspaceLoadMoreEvent(queryParameters: {'search': 'WS'}));
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect((bloc.state as WorkspaceLoaded).page, 6);
      expect((bloc.state as WorkspaceLoaded).workspaces.length, 120);

      repo.queryHistory.clear();
      rt.emitEvent(const RealtimeEvent(
        entity: RealtimeEntity.workspace,
        action: RealtimeAction.created,
        id: 'new-2',
      ));
      await Future<void>.delayed(const Duration(milliseconds: 50));

      // Gọi đúng 2 chunk với limit = 100 và cắt còn 120 items
      expect(repo.queryHistory.length, 2);
      expect(repo.queryHistory[0]['page'], 1);
      expect(repo.queryHistory[0]['limit'], 100);
      expect(repo.queryHistory[1]['page'], 2);
      expect(repo.queryHistory[1]['limit'], 100);
      final after6Pages = bloc.state as WorkspaceLoaded;
      expect(after6Pages.page, 6);
      expect(after6Pages.workspaces.length, 120);
      expect(after6Pages.total, 130);
      expect(after6Pages.totalPages, 7);
      expect(after6Pages.hasReachedMax, isFalse);

      // Load more trang 7 lấy tiếp 10 item cuối (121..130)
      bloc.add(const WorkspaceLoadMoreEvent(queryParameters: {'search': 'WS'}));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final finalState = bloc.state as WorkspaceLoaded;
      expect(finalState.page, 7);
      expect(finalState.workspaces.length, 130);
      expect(finalState.workspaces.last.id, '130');
      expect(finalState.hasReachedMax, isTrue);

      await bloc.close();
      rt.dispose();
    });
  });

  group('RealtimeListSync shouldHandle scope filter', () {
    test('ignores events for other workspaces when shouldHandle returns false', () async {
      final rt = _FakeRealtimeClient();
      final repo = _FakeWorkspaceRepository([
        _makeWorkspace(id: '1', name: 'Item 1'),
      ]);
      var currentItems = List<WorkspaceModel>.from(repo.items);
      final patches = <RealtimeListPatch<WorkspaceModel>>[];

      final sync = RealtimeListSync<WorkspaceModel>(
        realtimeClient: rt,
        entity: 'room',
        coalescerWindow: const Duration(milliseconds: 20),
        getId: (w) => w.id,
        getUpdatedAt: (w) => w.updatedAt,
        getSnapshot: () => RealtimeListSnapshot(
          items: currentItems,
          total: currentItems.length,
          page: 1,
          totalPages: 1,
          hasReachedMax: true,
        ),
        getQueryParameters: () => null,
        fetchPage: (params) => repo.getWorkspaces(queryParameters: params),
        fetchById: repo.getWorkspaceById,
        shouldHandle: (event) => event.workspaceId == 'ws-active',
        onPatch: patches.add,
      );

      // Event thuộc workspace khác -> bỏ qua
      rt.emitEvent(const RealtimeEvent(
        entity: 'room',
        action: RealtimeAction.created,
        id: 'r-other',
        workspaceId: 'ws-other',
      ));
      rt.emitEvent(const RealtimeEvent(
        entity: 'room',
        action: RealtimeAction.deleted,
        id: '1',
        workspaceId: 'ws-other',
      ));
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(repo.getWorkspacesCalls, 0);
      expect(patches, isEmpty);

      // Event thuộc workspace active -> xử lý bình thường
      rt.emitEvent(const RealtimeEvent(
        entity: 'room',
        action: RealtimeAction.deleted,
        id: '1',
        workspaceId: 'ws-active',
      ));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(patches.length, 1);
      expect(patches.first, isA<RealtimeRemoveItem<WorkspaceModel>>());

      sync.dispose();
      rt.dispose();
    });
  });

  group('ActiveWorkspaceCubit realtime', () {
    test('updates active workspace and falls back to next workspace when active is deleted', () async {
      final t1 = DateTime.utc(2026, 12, 1, 10, 0, 0);
      final t2 = DateTime.utc(2026, 12, 1, 10, 5, 0);
      final rt = _FakeRealtimeClient();
      final repo = _FakeWorkspaceRepository([
        _makeWorkspace(id: '1', name: 'WS 1', updatedAt: t1),
        _makeWorkspace(id: '2', name: 'WS 2', updatedAt: t1),
      ]);
      const storage = FlutterSecureStorage();
      final cubit = ActiveWorkspaceCubit(
        repository: repo,
        storage: storage,
        realtimeClient: rt,
        coalescerWindow: const Duration(milliseconds: 20),
      );

      await cubit.loadWorkspaces();
      expect(cubit.state.activeWorkspace?.id, '1');

      // Update active workspace
      repo.items[0] = _makeWorkspace(id: '1', name: 'WS 1 Renamed', updatedAt: t2);
      rt.emitEvent(RealtimeEvent(
        entity: RealtimeEntity.workspace,
        action: RealtimeAction.updated,
        id: '1',
        version: t2.toIso8601String(),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(cubit.state.activeWorkspace?.name, 'WS 1 Renamed');

      // Delete active workspace -> tự chuyển sang '2' và lưu storage
      rt.emitEvent(const RealtimeEvent(
        entity: RealtimeEntity.workspace,
        action: RealtimeAction.deleted,
        id: '1',
      ));
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(cubit.state.activeWorkspace?.id, '2');
      expect(cubit.state.workspaces.map((w) => w.id).toList(), ['2']);
      expect(await storage.read(key: 'active_workspace_id'), '2');

      await cubit.close();
      rt.dispose();
    });
  });
}
