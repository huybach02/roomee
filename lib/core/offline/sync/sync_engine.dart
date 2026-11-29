import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:roomee/core/contracts/local_crud_datasource.dart';
import 'package:roomee/core/network/network_sentinel.dart';
import 'package:roomee/core/offline/contracts/lookup_option.dart';
import 'package:roomee/core/offline/contracts/sync_dtos.dart';
import 'package:roomee/core/offline/datasource/lookup_local_datasource.dart';
import 'package:roomee/core/offline/hive/sync_mutation_store.dart';
import 'package:roomee/features/general/data/general_remote_datasource.dart';

/// Một module (workspaces, rooms, contracts...) đăng ký với [SyncEngine].
///
/// Engine giữ khoá/hàng đợi dùng chung cho cả tài khoản; module chỉ cung cấp
/// local datasource của mình và nhận lại đúng phần kết quả `entities[module]`
/// để áp dụng xuống cache cục bộ.
class SyncModuleBinding {
  SyncModuleBinding({
    required this.module,
    required this.local,
    this.lookupLocalDataSource,
    this.toLookupOption,
    this.removeLocalRecord,
    required this.isSyncingNotifier,
    required this.syncSuccessNotifier,
    required this.failedCountNotifier,
  });

  final String module;
  final LocalCrudDataSource local;
  final ILookupLocalDataSource? lookupLocalDataSource;
  final LookupOption Function(dynamic entity)? toLookupOption;
  final Future<void> Function(String accountId, String entityId)?
  removeLocalRecord;
  final ValueNotifier<bool> isSyncingNotifier;
  final ValueNotifier<bool?> syncSuccessNotifier;
  final ValueNotifier<int> failedCountNotifier;

  bool active = true;

  Future<void> applyLookups(String accountId, SyncResultDto result) async {
    final lookup = lookupLocalDataSource;
    if (lookup == null) return;

    for (final id in result.needDelete) {
      try {
        await lookup.removeOption(accountId: accountId, module: module, id: id);
      } catch (_) {}
    }

    final mapper = toLookupOption;
    if (mapper == null) return;
    for (final raw in result.needUpdate) {
      try {
        final item = local.itemFromJson(raw);
        await lookup.addOrUpdateOption(
          accountId: accountId,
          module: module,
          option: mapper(item),
        );
      } catch (_) {}
    }
  }
}

/// Bộ máy đồng bộ dùng chung cho toàn tài khoản.
///
/// - Chỉ có **một** callback được đăng ký với [NetworkSentinel].
/// - Chỉ có **một** khoá `_isReconciling` và một hàng đợi mutation cho cả tài khoản.
/// - Gộp dữ liệu của mọi module đã đăng ký vào **một** request `/general/sync`.
/// - Mỗi module chỉ áp dụng kết quả của chính module mình.
class SyncEngine {
  SyncEngine({
    this.getAccountId,
    this.syncMutationStore,
    GeneralRemoteDataSource? generalRemote,
    this.networkSentinel,
    this.reconcileCooldown = const Duration(seconds: 15),
    this.syncTimeout = const Duration(seconds: 10),
  }) : generalRemote = generalRemote ?? GeneralRemoteDataSource() {
    networkSentinel?.registerSyncCallback(_networkRestoredHandler);
  }

  final FutureOr<String?> Function()? getAccountId;
  final ISyncMutationStore? syncMutationStore;
  final GeneralRemoteDataSource generalRemote;
  final NetworkSentinel? networkSentinel;
  final Duration reconcileCooldown;
  final Duration syncTimeout;

  /// Giữ đúng tham chiếu callback để unregister chính xác khi dispose.
  late final Future<void> Function() _networkRestoredHandler =
      _onNetworkRestored;

  final Map<String, SyncModuleBinding> _modules = {};

  bool _disposed = false;
  bool _isReconciling = false;
  bool _hasPendingReconcile = false;
  DateTime? _lastSuccessfulSyncAt;
  Timer? _trailingCooldownTimer;
  Timer? _backoffRetryTimer;
  int _consecutiveFailures = 0;
  String? _lastSyncAccountId;
  Completer<void>? _activeReconcileCompleter;

  /// Đăng ký module. Nếu cùng tên module đã tồn tại (repository cũ chưa kịp
  /// dispose), binding mới thay thế và binding cũ bị vô hiệu hoá.
  SyncModuleBinding register(SyncModuleBinding binding) {
    if (_disposed) {
      binding.active = false;
      return binding;
    }
    final previous = _modules[binding.module];
    if (previous != null && !identical(previous, binding)) {
      previous.active = false;
    }
    _modules[binding.module] = binding;
    if (_isReconciling) {
      binding.isSyncingNotifier.value = true;
    }
    return binding;
  }

  /// Huỷ đăng ký. Chỉ xoá nếu binding truyền vào còn là binding hiện hành,
  /// tránh trường hợp repository cũ xoá nhầm binding của phiên mới.
  void unregister(SyncModuleBinding binding) {
    binding.active = false;
    if (identical(_modules[binding.module], binding)) {
      _modules.remove(binding.module);
    }
  }

  void dispose() {
    _disposed = true;
    networkSentinel?.unregisterSyncCallback(_networkRestoredHandler);
    _trailingCooldownTimer?.cancel();
    _trailingCooldownTimer = null;
    _backoffRetryTimer?.cancel();
    _backoffRetryTimer = null;
    _activeReconcileCompleter?.complete();
    _activeReconcileCompleter = null;
    for (final binding in _modules.values) {
      binding.active = false;
    }
    _modules.clear();
  }

  Future<String?> _currentAccountId() async {
    try {
      final id = await getAccountId?.call();
      if (id == null || id.isEmpty) return null;
      return id;
    } catch (_) {
      return null;
    }
  }

  /// Chủ động đẩy phiếu tồn đọng khi có mạng (thay vì chờ chuông của lính canh).
  Future<void> syncIfPending() async {
    if (_disposed || _modules.isEmpty) return;
    try {
      final isOnline = networkSentinel?.isOnline ?? true;
      if (!isOnline) return;
      final count = await pendingMutationCount();
      if (count <= 0) return;
      if (await _currentAccountId() == null) return;
      await syncNow().timeout(syncTimeout);
    } catch (_) {}
  }

  Future<void> _onNetworkRestored() async {
    if (_disposed || _modules.isEmpty) return;
    final accountId = await _currentAccountId();
    if (accountId == null) return;

    _backoffRetryTimer?.cancel();
    _backoffRetryTimer = null;
    _scheduleReconcile(accountId);
  }

  Future<void> syncNow() async {
    if (_disposed || _modules.isEmpty) return;
    final accountId = await _currentAccountId();
    if (accountId == null) return;

    _trailingCooldownTimer?.cancel();
    _trailingCooldownTimer = null;
    _backoffRetryTimer?.cancel();
    _backoffRetryTimer = null;

    if (_isReconciling) {
      _hasPendingReconcile = true;
      await (_activeReconcileCompleter?.future ?? Future.value());
      return;
    }

    await _runReconcileLoop();
  }

  /// Số phiếu đồng bộ đang chờ của tài khoản hiện tại (bao gồm cả phiếu đang gửi).
  Future<int> pendingMutationCount() async {
    final store = syncMutationStore;
    final accountId = await _currentAccountId();
    if (store == null || accountId == null) return 0;
    final all = await store.getMutations(accountId: accountId);
    return all
        .where(
          (m) =>
              m.status == SyncMutationStatus.pending ||
              m.status == SyncMutationStatus.inFlight,
        )
        .length;
  }

  /// Số phiếu bị từ chối / lỗi đồng bộ của tài khoản hiện tại.
  Future<int> failedMutationCount() async {
    final store = syncMutationStore;
    final accountId = await _currentAccountId();
    if (store == null || accountId == null) return 0;
    return (await store.getMutations(
      accountId: accountId,
      status: SyncMutationStatus.failed,
    )).length;
  }

  /// Danh sách các phiếu bị từ chối / lỗi đồng bộ của tài khoản hiện tại.
  Future<List<SyncMutation>> getFailedMutations() async {
    final store = syncMutationStore;
    final accountId = await _currentAccountId();
    if (store == null || accountId == null) return const [];
    return store.getMutations(
      accountId: accountId,
      status: SyncMutationStatus.failed,
    );
  }

  /// Xoá 1 phiếu lỗi hoặc đang chờ cụ thể.
  /// Nếu [removeLocalRecord] là true và đó là phiếu create, đồng thời xoá bản ghi
  /// trong local cache của đúng module sở hữu phiếu.
  Future<void> discardMutation({
    required String mutationId,
    bool removeLocalRecord = true,
  }) async {
    final store = syncMutationStore;
    final accountId = await _currentAccountId();
    if (store == null || accountId == null) return;

    final mutations = await store.getMutations(accountId: accountId);
    final target = mutations.where((m) => m.id == mutationId).firstOrNull;

    await store.removeMutations(
      accountId: accountId,
      mutationIds: [mutationId],
    );

    if (removeLocalRecord &&
        target != null &&
        target.action == SyncMutationAction.create) {
      final binding = _modules[target.module];
      if (binding != null && binding.active) {
        await binding.removeLocalRecord?.call(accountId, target.entityId);
      }
    }

    _setAllFailedCount(await failedMutationCount());
  }

  /// Thử gửi lại một phiếu đang bị lỗi (chuyển trạng thái về pending).
  Future<void> retryFailedMutation({
    required String mutationId,
    Map<String, dynamic>? updatedData,
  }) async {
    final store = syncMutationStore;
    final accountId = await _currentAccountId();
    if (store == null || accountId == null) return;

    await store.resetMutationToPending(
      accountId: accountId,
      mutationId: mutationId,
      updatedData: updatedData,
    );
    _setAllFailedCount(await failedMutationCount());
    unawaited(_scheduleForCurrentAccount());
  }

  /// Đẩy các phiếu đang chờ lên server (chỉ push, không kéo/đối soát dữ liệu).
  /// Dùng trước khi đăng xuất để không mất thay đổi chưa gửi.
  Future<void> flushPendingMutations() async {
    final store = syncMutationStore;
    final accountId = await _currentAccountId();
    if (store == null || accountId == null) return;

    // Chờ lượt đối soát đang chạy xong để không tranh chấp trạng thái inFlight.
    if (_isReconciling) {
      await (_activeReconcileCompleter?.future ?? Future.value());
    }

    // Sau khi chờ, tài khoản có thể đã đổi -> không đẩy phiếu của phiên cũ.
    if (_disposed || await _currentAccountId() != accountId) return;

    final pending = await store.getMutations(
      accountId: accountId,
      status: SyncMutationStatus.pending,
    );
    if (pending.isEmpty) return;

    try {
      await store.markMutationsAsInFlight(
        accountId: accountId,
        mutationIds: pending.map((m) => m.id).toList(),
      );

      final response = await generalRemote.sync(
        mutations: pending,
        entities: const {},
      );
      final applied = response.data?.appliedMutationIds ?? const <String>[];
      if (applied.isNotEmpty) {
        await store.removeMutations(accountId: accountId, mutationIds: applied);
      }
      final rejected =
          response.data?.rejectedMutations ?? const <SyncRejectedMutationDto>[];
      if (rejected.isNotEmpty) {
        await store.markMutationsAsFailed(
          accountId: accountId,
          failures: rejected,
        );
      }
      await store.resetInFlightMutations(accountId: accountId);
    } catch (e) {
      await store.resetInFlightMutations(accountId: accountId);
      debugPrint('[SyncEngine] Flush mutations error: $e');
    }
  }

  /// Xoá toàn bộ phiếu đang chờ của tài khoản hiện tại.
  Future<void> discardPendingMutations() async {
    final store = syncMutationStore;
    final accountId = await _currentAccountId();
    if (store == null || accountId == null) return;
    await store.clearAccount(accountId: accountId);
  }

  /// Lên lịch đối soát sau khi module vừa ghi cache từ dữ liệu online.
  void scheduleReconcile(String accountId) {
    if (_disposed || _modules.isEmpty || accountId.isEmpty) return;
    _scheduleReconcile(accountId);
  }

  Future<void> _scheduleForCurrentAccount() async {
    if (_disposed || _modules.isEmpty) return;
    final accountId = await _currentAccountId();
    if (accountId == null) return;
    _scheduleReconcile(accountId);
  }

  void _scheduleReconcile(String accountId) {
    if (_disposed || _modules.isEmpty) return;

    // Cooldown không được "dính" sang tài khoản khác sau khi đổi phiên.
    if (_lastSyncAccountId != accountId) {
      _lastSyncAccountId = accountId;
      _lastSuccessfulSyncAt = null;
      _trailingCooldownTimer?.cancel();
      _trailingCooldownTimer = null;
    }

    if (_isReconciling) {
      _hasPendingReconcile = true;
      return;
    }

    final now = DateTime.now();
    if (_lastSuccessfulSyncAt != null &&
        reconcileCooldown > Duration.zero &&
        now.difference(_lastSuccessfulSyncAt!) < reconcileCooldown) {
      final remaining =
          reconcileCooldown - now.difference(_lastSuccessfulSyncAt!);
      _trailingCooldownTimer ??= Timer(remaining, () {
        _trailingCooldownTimer = null;
        unawaited(_scheduleForCurrentAccount());
      });
      return;
    }

    _trailingCooldownTimer?.cancel();
    _trailingCooldownTimer = null;

    unawaited(_runReconcileLoop());
  }

  Future<void> _runReconcileLoop() async {
    if (_disposed || _modules.isEmpty) return;

    _isReconciling = true;
    _activeReconcileCompleter = Completer<void>();
    _setAllSyncSuccess(null);
    _setAllSyncing(true);
    try {
      do {
        _hasPendingReconcile = false;
        // Luôn đối soát theo tài khoản hiện tại: tránh dùng accountId cũ của
        // phiên trước khi người dùng đăng xuất / đổi tài khoản.
        final currentAccountId = await _currentAccountId();
        if (currentAccountId == null) break;
        if (_lastSyncAccountId != currentAccountId) {
          _lastSyncAccountId = currentAccountId;
          _lastSuccessfulSyncAt = null;
        }
        final success = await _reconcile(currentAccountId);
        if (success) {
          _lastSuccessfulSyncAt = DateTime.now();
          _consecutiveFailures = 0;
          _backoffRetryTimer?.cancel();
          _backoffRetryTimer = null;
        } else {
          _handleReconcileFailure();
        }
      } while (_hasPendingReconcile && !_disposed);
    } finally {
      _isReconciling = false;
      _hasPendingReconcile = false;
      _setAllSyncing(false);
      _activeReconcileCompleter?.complete();
      _activeReconcileCompleter = null;
    }
  }

  void _handleReconcileFailure() {
    if (_disposed) return;
    _consecutiveFailures++;
    // Exponential backoff: 2s, 4s, 8s, 16s, 32s, tối đa 60s
    final delaySeconds = math.min(
      2 * math.pow(2, _consecutiveFailures - 1).toInt(),
      60,
    );
    _backoffRetryTimer?.cancel();
    _backoffRetryTimer = Timer(Duration(seconds: delaySeconds), () {
      _backoffRetryTimer = null;
      unawaited(_scheduleForCurrentAccount());
    });
  }

  Future<bool> _reconcile(String accountId) async {
    if (_disposed) return true;

    final store = syncMutationStore;
    final modules = _modules.values.where((m) => m.active).toList();
    if (modules.isEmpty) return true;

    try {
      final pendingMutations =
          await store?.getMutations(
            accountId: accountId,
            status: SyncMutationStatus.pending,
          ) ??
          const <SyncMutation>[];

      final mainItems = <String, List<SyncItemDto>>{};
      final relationItems = <String, List<SyncItemDto>>{};
      for (final module in modules) {
        final items = await module.local.getSyncItems(accountId: accountId);
        if (items.isNotEmpty) {
          mainItems[module.module] = items;
        }

        final relations = await module.local.getRelationSyncItems(
          accountId: accountId,
        );
        relations.forEach((key, items) {
          if (items.isEmpty) return;
          relationItems.putIfAbsent(key, () => <SyncItemDto>[]).addAll(items);
        });
      }

      if (pendingMutations.isEmpty &&
          mainItems.isEmpty &&
          relationItems.isEmpty) {
        return true;
      }

      final payload = <String, List<SyncItemDto>>{
        for (final entry in mainItems.entries) entry.key: List.of(entry.value),
      };
      relationItems.forEach((key, items) {
        payload.putIfAbsent(key, () => <SyncItemDto>[]).addAll(items);
      });
      for (final entry in payload.entries) {
        final seenIds = <String>{};
        entry.value.retainWhere((item) => seenIds.add(item.id));
      }

      // Tài khoản đã đổi trong lúc chuẩn bị payload -> dừng trước khi gửi.
      if (_disposed || await _currentAccountId() != accountId) {
        return false;
      }

      if (pendingMutations.isNotEmpty && store != null) {
        await store.markMutationsAsInFlight(
          accountId: accountId,
          mutationIds: pendingMutations.map((m) => m.id).toList(),
        );
      }

      final response = await generalRemote.sync(
        mutations: pendingMutations,
        entities: payload,
      );

      // Tài khoản có thể đã đổi trong lúc request đang bay -> không áp dụng
      // kết quả vào cache của tài khoản mới.
      if (_disposed || await _currentAccountId() != accountId) {
        await store?.resetInFlightMutations(accountId: accountId);
        return false;
      }

      if (!response.success || response.data == null) {
        await store?.resetInFlightMutations(accountId: accountId);
        _setAllSyncSuccess(false);
        return false;
      }

      final syncData = response.data!;

      if (syncData.appliedMutationIds.isNotEmpty && store != null) {
        await store.removeMutations(
          accountId: accountId,
          mutationIds: syncData.appliedMutationIds,
        );
      }

      if (syncData.rejectedMutations.isNotEmpty && store != null) {
        await store.markMutationsAsFailed(
          accountId: accountId,
          failures: syncData.rejectedMutations,
        );
      }

      if (store != null) {
        await store.resetInFlightMutations(accountId: accountId);
      }

      final protectedCreateIds =
          await store?.getProtectedCreateEntityIds(accountId: accountId) ??
          const <String>{};

      final remainingPending =
          await store?.getMutations(
            accountId: accountId,
            status: SyncMutationStatus.pending,
          ) ??
          const <SyncMutation>[];
      final pendingEntityIds = remainingPending.map((m) => m.entityId).toSet();

      final appliedModules = <String>{};
      if (syncData.appliedMutationIds.isNotEmpty) {
        final moduleByMutationId = <String, String>{
          for (final mutation in pendingMutations) mutation.id: mutation.module,
        };
        for (final id in syncData.appliedMutationIds) {
          final module = moduleByMutationId[id];
          if (module != null) appliedModules.add(module);
        }
      }

      // Kết quả của các store quan hệ (vd: users) không thuộc module chính nào.
      var relationHadChanges = false;
      final relationResults = <String, SyncResultDto>{};
      syncData.entities.forEach((key, result) {
        if (mainItems.containsKey(key)) return;
        final safe = _guardResult(
          result,
          protectedCreateIds: protectedCreateIds,
          pendingEntityIds: pendingEntityIds,
        );
        relationResults[key] = safe;
        if (safe.needUpdate.isNotEmpty || safe.needDelete.isNotEmpty) {
          relationHadChanges = true;
        }
      });

      for (final module in modules) {
        if (!module.active) continue;

        final result = syncData.entities[module.module];
        var moduleHadChanges =
            appliedModules.contains(module.module) || relationHadChanges;

        if (result != null) {
          final safe = _guardResult(
            result,
            protectedCreateIds: protectedCreateIds,
            pendingEntityIds: pendingEntityIds,
          );
          if (safe.needUpdate.isNotEmpty || safe.needDelete.isNotEmpty) {
            moduleHadChanges = true;
          }
          await module.local.applySyncResult(
            accountId: accountId,
            result: safe,
          );
          await module.applyLookups(accountId, safe);
        }

        if (!module.active) continue;

        module.syncSuccessNotifier.value = syncData.rejectedMutations.isEmpty
            ? (moduleHadChanges ? true : null)
            : false;
      }

      if (relationResults.isNotEmpty) {
        for (final module in modules) {
          if (!module.active) continue;
          await module.local.applyRelationSync(
            accountId: accountId,
            relationResults: relationResults,
          );
        }
      }

      return true;
    } catch (e, s) {
      if (store != null) {
        await store.resetInFlightMutations(accountId: accountId);
      }
      _setAllSyncSuccess(false);
      debugPrint('[SyncEngine] Reconciliation error: $e\n$s');
      return false;
    } finally {
      _setAllFailedCount(await failedMutationCount());
    }
  }

  SyncResultDto _guardResult(
    SyncResultDto result, {
    required Set<String> protectedCreateIds,
    required Set<String> pendingEntityIds,
  }) {
    final safeNeedDelete = protectedCreateIds.isEmpty
        ? result.needDelete
        : result.needDelete
              .where((id) => !protectedCreateIds.contains(id))
              .toList();

    final safeNeedUpdate = pendingEntityIds.isEmpty
        ? result.needUpdate
        : result.needUpdate
              .where(
                (item) => !pendingEntityIds.contains(item['id']?.toString()),
              )
              .toList();

    return SyncResultDto(
      needUpdate: safeNeedUpdate,
      needDelete: safeNeedDelete,
    );
  }

  void _setAllSyncing(bool value) {
    if (_disposed) return;
    for (final module in _modules.values) {
      if (module.active) {
        module.isSyncingNotifier.value = value;
      }
    }
  }

  void _setAllSyncSuccess(bool? value) {
    if (_disposed) return;
    for (final module in _modules.values) {
      if (module.active) {
        module.syncSuccessNotifier.value = value;
      }
    }
  }

  void _setAllFailedCount(int value) {
    if (_disposed) return;
    for (final module in _modules.values) {
      if (module.active) {
        module.failedCountNotifier.value = value;
      }
    }
  }
}
