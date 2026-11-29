import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/contracts/local_crud_datasource.dart';
import 'package:roomee/core/contracts/remote_crud_datasource.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/network.dart';
import 'package:roomee/core/network/network_sentinel.dart';
import 'package:roomee/core/offline/contracts/sync_dtos.dart';
import 'package:roomee/core/offline/hive/sync_mutation_store.dart';
import 'package:roomee/core/offline/query/offline_page.dart';
import 'package:roomee/core/offline/repository/offline_crud_repository.dart';
import 'package:roomee/core/offline/sync/sync_engine.dart';
import 'package:roomee/features/general/data/general_remote_datasource.dart';

class _Item {
  const _Item(this.id);

  final String id;
}

class _FakeLocal implements LocalCrudDataSource<_Item, String> {
  _FakeLocal(this.entityName);

  @override
  final String entityName;

  List<SyncItemDto> syncItems = [];
  SyncResultDto? appliedSyncResult;

  @override
  Future<void> cacheRemotePage({
    required String accountId,
    required List<_Item> items,
    bool isComplete = false,
  }) async {}

  @override
  Future<OfflinePage<_Item>> queryPage({
    required String accountId,
    required Map<String, dynamic> queryParameters,
  }) async => throw UnimplementedError();

  @override
  Future<_Item?> getById({
    required String accountId,
    required String id,
  }) async => null;

  @override
  Future<void> cacheCreated({
    required String accountId,
    required _Item item,
  }) async {}

  @override
  Future<void> cacheUpdated({
    required String accountId,
    required _Item item,
  }) async {}

  @override
  Future<void> remove({required String accountId, required String id}) async {}

  @override
  Future<void> clearAccount({required String accountId}) async {}

  @override
  Future<List<SyncItemDto>> getSyncItems({required String accountId}) async =>
      syncItems;

  @override
  Future<Map<String, List<SyncItemDto>>> getRelationSyncItems({
    required String accountId,
  }) async => const {};

  @override
  Future<void> applySyncResult({
    required String accountId,
    required SyncResultDto result,
  }) async {
    appliedSyncResult = result;
  }

  @override
  Future<void> applyRelationSync({
    required String accountId,
    required Map<String, SyncResultDto> relationResults,
  }) async {}

  @override
  _Item itemFromJson(Map<String, dynamic> json) => _Item(json['id'].toString());

  @override
  Map<String, dynamic> itemToJson(_Item item) => {'id': item.id};
}

class _FakeRemoteCrud implements RemoteCrudDataSource<_Item, String> {
  @override
  Future<ApiResponse<PaginationModel<_Item>>> getAll({
    Map<String, dynamic>? queryParameters,
  }) async => throw UnimplementedError();

  @override
  Future<ApiResponse<_Item>> getById(String id) async =>
      throw UnimplementedError();

  @override
  Future<ApiResponse<_Item>> create(Map<String, dynamic> data) async =>
      throw UnimplementedError();

  @override
  Future<ApiResponse<_Item>> update(
    String id,
    Map<String, dynamic> data,
  ) async => throw UnimplementedError();

  @override
  Future<ApiResponse<void>> deleteById(String id) async =>
      throw UnimplementedError();
}

class _RecordingGeneralRemote extends GeneralRemoteDataSource {
  int syncCallCount = 0;
  List<SyncMutation>? lastMutations;
  Map<String, List<SyncItemDto>>? lastEntities;
  Completer<void>? gate;
  SyncResponseDto response = const SyncResponseDto();

  @override
  Future<ApiResponse<SyncResponseDto>> sync({
    List<SyncMutation>? mutations,
    required Map<String, List<SyncItemDto>> entities,
  }) async {
    syncCallCount++;
    lastMutations = mutations;
    lastEntities = entities;
    if (gate != null) {
      await gate!.future;
    }
    return ApiResponse(data: response, success: true, message: 'OK');
  }
}

class _FakeMutationStore implements ISyncMutationStore {
  final List<SyncMutation> mutations = [];

  @override
  Future<void> addMutation({
    required String accountId,
    required SyncMutation mutation,
  }) async {
    mutations.add(mutation);
  }

  @override
  Future<List<SyncMutation>> getMutations({
    required String accountId,
    String? module,
    SyncMutationStatus? status,
  }) async {
    return mutations
        .where(
          (m) =>
              (module == null || m.module == module) &&
              (status == null || m.status == status),
        )
        .toList();
  }

  @override
  Future<void> removeMutations({
    required String accountId,
    required List<String> mutationIds,
  }) async {
    mutations.removeWhere((m) => mutationIds.contains(m.id));
  }

  @override
  Future<void> markMutationsAsInFlight({
    required String accountId,
    required List<String> mutationIds,
  }) async {
    for (var i = 0; i < mutations.length; i++) {
      if (mutationIds.contains(mutations[i].id)) {
        mutations[i] = mutations[i].copyWith(
          status: SyncMutationStatus.inFlight,
        );
      }
    }
  }

  @override
  Future<void> resetInFlightMutations({String? accountId}) async {
    for (var i = 0; i < mutations.length; i++) {
      if (mutations[i].status == SyncMutationStatus.inFlight) {
        mutations[i] = mutations[i].copyWith(
          status: SyncMutationStatus.pending,
        );
      }
    }
  }

  @override
  Future<void> markMutationsAsFailed({
    required String accountId,
    required List<SyncRejectedMutationDto> failures,
  }) async {
    for (final failure in failures) {
      final index = mutations.indexWhere((m) => m.id == failure.id);
      if (index != -1) {
        mutations[index] = mutations[index].copyWith(
          status: SyncMutationStatus.failed,
          errorMessage: failure.reason,
          statusCode: failure.statusCode,
          errorDetails: failure.details,
        );
      }
    }
  }

  @override
  Future<void> resetMutationToPending({
    required String accountId,
    required String mutationId,
    Map<String, dynamic>? updatedData,
  }) async {
    final index = mutations.indexWhere((m) => m.id == mutationId);
    if (index != -1) {
      mutations[index] = mutations[index].copyWith(
        status: SyncMutationStatus.pending,
        data: updatedData ?? mutations[index].data,
      );
    }
  }

  @override
  Future<Set<String>> getProtectedCreateEntityIds({
    required String accountId,
    String? module,
  }) async {
    return mutations
        .where(
          (m) =>
              m.action == SyncMutationAction.create &&
              (module == null || m.module == module),
        )
        .map((m) => m.entityId)
        .toSet();
  }

  @override
  Future<void> clearAccount({required String accountId}) async {
    mutations.clear();
  }

  @override
  Future<int> purgeExpired({required Duration maxAge}) async => 0;
}

SyncModuleBinding _binding(
  String module,
  _FakeLocal local, {
  ValueNotifier<bool?>? success,
}) {
  return SyncModuleBinding(
    module: module,
    local: local,
    isSyncingNotifier: ValueNotifier<bool>(false),
    syncSuccessNotifier: success ?? ValueNotifier<bool?>(null),
    failedCountNotifier: ValueNotifier<int>(0),
  );
}

void main() {
  late _FakeMutationStore store;
  late _RecordingGeneralRemote remote;
  late SyncEngine engine;

  setUp(() {
    store = _FakeMutationStore();
    remote = _RecordingGeneralRemote();
    engine = SyncEngine(
      getAccountId: () => 'acc-1',
      syncMutationStore: store,
      generalRemote: remote,
      reconcileCooldown: Duration.zero,
    );
  });

  tearDown(() {
    engine.dispose();
  });

  test('một engine gộp mutation của mọi module vào đúng một request', () async {
    final workspaces = _FakeLocal('workspaces')
      ..syncItems = [const SyncItemDto(id: 'ws-1')];
    final rooms = _FakeLocal('rooms')
      ..syncItems = [const SyncItemDto(id: 'room-1')];

    engine.register(_binding('workspaces', workspaces));
    engine.register(_binding('rooms', rooms));

    await store.addMutation(
      accountId: 'acc-1',
      mutation: SyncMutation(
        id: 'mut-ws',
        module: 'workspaces',
        action: SyncMutationAction.update,
        entityId: 'ws-1',
      ),
    );
    await store.addMutation(
      accountId: 'acc-1',
      mutation: SyncMutation(
        id: 'mut-room',
        module: 'rooms',
        action: SyncMutationAction.update,
        entityId: 'room-1',
      ),
    );

    remote.response = const SyncResponseDto(
      appliedMutationIds: ['mut-ws', 'mut-room'],
    );

    await engine.syncNow();

    expect(remote.syncCallCount, 1);
    expect(
      remote.lastMutations!.map((m) => m.id),
      containsAll(['mut-ws', 'mut-room']),
    );
    expect(remote.lastEntities!.keys, containsAll(['workspaces', 'rooms']));
    expect(store.mutations, isEmpty);
  });

  test('phiếu đang gửi không bị worker thứ hai gửi trùng', () async {
    final workspaces = _FakeLocal('workspaces');
    engine.register(_binding('workspaces', workspaces));

    await store.addMutation(
      accountId: 'acc-1',
      mutation: SyncMutation(
        id: 'mut-1',
        module: 'workspaces',
        action: SyncMutationAction.update,
        entityId: 'ws-1',
      ),
    );

    remote.gate = Completer<void>();
    remote.response = const SyncResponseDto(appliedMutationIds: ['mut-1']);
    final first = engine.syncNow();
    await Future<void>.delayed(Duration.zero);

    // worker thứ hai xin chạy trong lúc worker đầu đang bay
    final second = engine.syncNow();
    remote.gate!.complete();
    await Future.wait([first, second]);

    // Một request duy nhất chứa đúng 1 phiếu, không gửi lặp.
    expect(remote.syncCallCount, 1);
    expect(remote.lastMutations!.where((m) => m.id == 'mut-1').length, 1);
  });

  test(
    'dispose repository huỷ đăng ký module khỏi engine dùng chung',
    () async {
      final workspaces = _FakeLocal('workspaces');
      final repository = OfflineCrudRepository<_Item, String>(
        remote: _FakeRemoteCrud(),
        local: workspaces,
        getAccountId: () => 'acc-1',
        syncMutationStore: store,
        syncEngine: engine,
      );

      await store.addMutation(
        accountId: 'acc-1',
        mutation: SyncMutation(
          id: 'mut-1',
          module: 'workspaces',
          action: SyncMutationAction.update,
          entityId: 'ws-1',
        ),
      );

      repository.dispose();
      await engine.syncNow();

      expect(remote.syncCallCount, 0);
      expect(store.mutations.length, 1);
    },
  );

  test('dispose engine huỷ callback khỏi NetworkSentinel', () async {
    final sentinel = NetworkSentinel(
      initialStatus: NetworkStatus.online,
      syncCooldown: Duration.zero,
    );
    final workspaces = _FakeLocal('workspaces')
      ..syncItems = [const SyncItemDto(id: 'ws-1')];
    final sentinelEngine = SyncEngine(
      getAccountId: () => 'acc-1',
      syncMutationStore: store,
      generalRemote: remote,
      networkSentinel: sentinel,
      reconcileCooldown: Duration.zero,
    );
    sentinelEngine.register(_binding('workspaces', workspaces));

    sentinel.triggerSync(force: true);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(remote.syncCallCount, 1);

    sentinelEngine.dispose();
    sentinel.triggerSync(force: true);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    // Engine đã dispose -> callback đã được gỡ, không phát sinh request mới.
    expect(remote.syncCallCount, 1);
    sentinel.dispose();
  });

  test('kết quả trả về sau khi đổi tài khoản không được áp dụng', () async {
    final workspaces = _FakeLocal('workspaces')
      ..syncItems = [const SyncItemDto(id: 'ws-1')];
    var accountId = 'acc-1';

    engine.register(_binding('workspaces', workspaces));
    engine.dispose();

    engine = SyncEngine(
      getAccountId: () => accountId,
      syncMutationStore: store,
      generalRemote: remote,
      reconcileCooldown: Duration.zero,
    );
    engine.register(_binding('workspaces', workspaces));

    remote.gate = Completer<void>();
    remote.response = const SyncResponseDto(
      entities: {
        'workspaces': SyncResultDto(
          needUpdate: [
            {'id': 'ws-1'},
          ],
        ),
      },
    );

    final syncFuture = engine.syncNow();
    await Future<void>.delayed(Duration.zero);

    // Người dùng đăng xuất và đăng nhập tài khoản khác trong lúc request đang bay.
    accountId = 'acc-2';
    remote.gate!.complete();
    await syncFuture;

    expect(workspaces.appliedSyncResult, isNull);
  });
}
