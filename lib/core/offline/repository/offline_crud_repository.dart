import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:roomee/core/contracts/local_crud_datasource.dart';
import 'package:roomee/core/contracts/remote_crud_datasource.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/network/network_sentinel.dart';
import 'package:roomee/core/offline/contracts/app_uuid.dart';
import 'package:roomee/core/offline/contracts/lookup_option.dart';
import 'package:roomee/core/offline/contracts/sync_dtos.dart';
import 'package:roomee/core/offline/datasource/lookup_local_datasource.dart';
import 'package:roomee/core/offline/hive/sync_mutation_store.dart';
import 'package:roomee/core/offline/policy/offline_error_policy.dart';
import 'package:roomee/core/offline/query/offline_page.dart';
import 'package:roomee/core/offline/sync/sync_engine.dart';
import 'package:roomee/features/general/data/general_remote_datasource.dart';

/// Tầng điều phối CRUD offline của một module.
///
/// Toàn bộ logic đồng bộ (khoá, hàng đợi mutation, cooldown, backoff, gọi
/// `/general/sync`) được uỷ thác cho [SyncEngine] dùng chung. Repository chỉ
/// đăng ký module của mình và áp dụng kết quả của chính module đó.
class OfflineCrudRepository<T, ID> {
  final RemoteCrudDataSource<T, ID> remote;
  final LocalCrudDataSource<T, ID>? local;
  final OfflineErrorPolicy errorPolicy;
  final FutureOr<String?> Function()? getAccountId;
  final Duration syncTimeout;
  final ISyncMutationStore? syncMutationStore;
  final ILookupLocalDataSource? lookupLocalDataSource;
  final LookupOption Function(T entity)? toLookupOption;
  final ValueNotifier<bool> isSyncingNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<bool?> syncSuccessNotifier = ValueNotifier<bool?>(null);
  final ValueNotifier<int> failedCountNotifier = ValueNotifier<int>(0);

  final SyncEngine _syncEngine;
  final bool _ownsSyncEngine;
  bool _disposed = false;
  SyncModuleBinding? _binding;

  bool get isSyncing => isSyncingNotifier.value;

  OfflineCrudRepository({
    required this.remote,
    this.local,
    this.errorPolicy = const DefaultOfflineErrorPolicy(),
    this.getAccountId,
    this.syncMutationStore,
    GeneralRemoteDataSource? generalRemote,
    Duration reconcileCooldown = const Duration(seconds: 15),
    this.syncTimeout = const Duration(seconds: 10),
    NetworkSentinel? networkSentinel,
    this.lookupLocalDataSource,
    this.toLookupOption,
    SyncEngine? syncEngine,
  }) : _ownsSyncEngine = syncEngine == null,
       _syncEngine =
           syncEngine ??
           SyncEngine(
             getAccountId: getAccountId,
             syncMutationStore: syncMutationStore,
             generalRemote: generalRemote,
             networkSentinel: networkSentinel,
             reconcileCooldown: reconcileCooldown,
             syncTimeout: syncTimeout,
           ) {
    final localDataSource = local;
    final lookupMapper = toLookupOption;
    if (localDataSource != null) {
      _binding = _syncEngine.register(
        SyncModuleBinding(
          module: localDataSource.entityName,
          local: localDataSource,
          lookupLocalDataSource: lookupLocalDataSource,
          toLookupOption: lookupMapper == null
              ? null
              : (entity) => lookupMapper(entity as T),
          removeLocalRecord: (accountId, entityId) async {
            // Giữ đúng ngữ nghĩa cũ: chỉ xoá local khi entityId khớp kiểu ID
            // của module (tránh ép String vào khoá kiểu khác).
            if (entityId is ID) {
              await localDataSource.remove(
                accountId: accountId,
                id: entityId as ID,
              );
              final lookup = lookupLocalDataSource;
              if (lookup != null) {
                try {
                  await lookup.removeOption(
                    accountId: accountId,
                    module: localDataSource.entityName,
                    id: entityId,
                  );
                } catch (_) {}
              }
            }
          },
          isSyncingNotifier: isSyncingNotifier,
          syncSuccessNotifier: syncSuccessNotifier,
          failedCountNotifier: failedCountNotifier,
        ),
      );
    }
  }

  /// Huỷ đăng ký module khỏi [SyncEngine] và giải phóng notifier.
  void dispose() {
    if (_disposed) return;
    _disposed = true;

    final binding = _binding;
    if (binding != null) {
      _syncEngine.unregister(binding);
      _binding = null;
    }
    if (_ownsSyncEngine) {
      _syncEngine.dispose();
    }
    isSyncingNotifier.dispose();
    syncSuccessNotifier.dispose();
    failedCountNotifier.dispose();
  }

  /// Chủ động đẩy phiếu tồn đọng khi có mạng.
  Future<void> syncIfPending() => _syncEngine.syncIfPending();

  Future<OfflinePage<T>> getAll({Map<String, dynamic>? queryParameters}) async {
    // Nếu sổ đang còn phiếu chờ đồng bộ:
    // Chờ một lượt đồng bộ hoàn tất để máy chủ cập nhật dữ liệu mới nhất trước khi tải danh sách online,
    // tránh trường hợp trang online đầu tiên che mất thay đổi vừa sửa offline.
    if (syncMutationStore != null && getAccountId != null) {
      try {
        final pendingCount = await _syncEngine.pendingMutationCount();
        if (pendingCount > 0) {
          await _syncEngine.syncNow().timeout(syncTimeout);
        }
      } catch (_) {
        // Nếu timeout hoặc lỗi mạng, tiếp tục luồng bên dưới để fallback về local cache
      }
    }

    try {
      final response = await remote.getAll(queryParameters: queryParameters);
      final data = response.data;
      if (data == null) {
        throw ServerException(message: t('errors.invalidServerResponse'));
      }

      final page = OfflinePage.fromPaginationModel(data);

      if (local != null && getAccountId != null) {
        try {
          final accountId = await getAccountId!();
          if (accountId != null && accountId.isNotEmpty) {
            await local!.cacheRemotePage(
              accountId: accountId,
              items: data.data,
              isComplete: false,
            );

            // Tự động đối soát ngầm (Reconcile / 2-Way Sync) có coalescing + cooldown
            _syncEngine.scheduleReconcile(accountId);
          }
        } catch (_) {
          // Fault-tolerant caching: log and do not fail online API request
        }
      }

      return page;
    } catch (error) {
      if (!errorPolicy.shouldFallback(error) ||
          local == null ||
          getAccountId == null) {
        rethrow;
      }

      final accountId = await getAccountId!();
      if (accountId == null || accountId.isEmpty) {
        rethrow;
      }

      final localResult = await local!.queryPage(
        accountId: accountId,
        queryParameters: queryParameters ?? const {},
      );

      if (localResult.total == 0) {
        final hasAny = await local!.queryPage(
          accountId: accountId,
          queryParameters: const {'limit': 1},
        );
        if (hasAny.total == 0) {
          rethrow;
        }
      }

      return localResult;
    }
  }

  Future<T> getById(ID id) async {
    try {
      final response = await remote.getById(id);
      final data = response.data;
      if (data == null) {
        throw ServerException(message: t('errors.invalidServerResponse'));
      }

      if (local != null && getAccountId != null) {
        try {
          final accountId = await getAccountId!();
          if (accountId != null && accountId.isNotEmpty) {
            await local!.cacheUpdated(accountId: accountId, item: data);
          }
        } catch (_) {}
      }

      return data;
    } catch (error) {
      if (!errorPolicy.shouldFallback(error) ||
          local == null ||
          getAccountId == null) {
        rethrow;
      }

      final accountId = await getAccountId!();
      if (accountId == null || accountId.isEmpty) {
        rethrow;
      }

      final localItem = await local!.getById(accountId: accountId, id: id);
      if (localItem != null) {
        return localItem;
      }

      rethrow;
    }
  }

  Future<T> create(Map<String, dynamic> data) async {
    final id = data['id']?.toString();
    final entityId = (id == null || id.isEmpty) ? AppUuid.v4() : id;
    final requestData = <String, dynamic>{...data, 'id': entityId};

    try {
      final response = await remote.create(requestData);
      final responseData = response.data;
      if (responseData == null) {
        throw ServerException(message: t('errors.invalidServerResponse'));
      }

      if (local != null && getAccountId != null) {
        try {
          final accountId = await getAccountId!();
          if (accountId != null && accountId.isNotEmpty) {
            await local!.cacheCreated(accountId: accountId, item: responseData);
            if (lookupLocalDataSource != null && toLookupOption != null) {
              await lookupLocalDataSource!.addOrUpdateOption(
                accountId: accountId,
                module: local!.entityName,
                option: toLookupOption!(responseData),
              );
            }
          }
        } catch (_) {}
      }

      return responseData;
    } catch (error) {
      if (!errorPolicy.shouldFallback(error) ||
          local == null ||
          getAccountId == null) {
        rethrow;
      }

      final accountId = await getAccountId!();
      if (accountId == null || accountId.isEmpty) {
        rethrow;
      }

      // Xử lý tạo mới khi offline — dùng lại đúng entityId đã gửi ở nhánh online
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final offlineData = <String, dynamic>{
        ...requestData,
        if (data['userId'] == null ||
            (data['userId'] is String && (data['userId'] as String).isEmpty))
          'userId': accountId,
        'createdAt': data['createdAt'] ?? nowIso,
        'updatedAt': nowIso,
      };

      final offlineItem = local!.itemFromJson(offlineData);
      await local!.cacheCreated(accountId: accountId, item: offlineItem);

      if (lookupLocalDataSource != null && toLookupOption != null) {
        try {
          await lookupLocalDataSource!.addOrUpdateOption(
            accountId: accountId,
            module: local!.entityName,
            option: toLookupOption!(offlineItem),
          );
        } catch (_) {}
      }

      if (syncMutationStore != null) {
        await syncMutationStore!.addMutation(
          accountId: accountId,
          mutation: SyncMutation(
            id: AppUuid.v4(),
            module: local!.entityName,
            action: SyncMutationAction.create,
            entityId: entityId,
            data: offlineData,
          ),
        );
      }

      return offlineItem;
    }
  }

  Future<T> update(ID id, Map<String, dynamic> data) async {
    try {
      final response = await remote.update(id, data);
      final responseData = response.data;
      if (responseData == null) {
        throw ServerException(message: t('errors.invalidServerResponse'));
      }

      if (local != null && getAccountId != null) {
        try {
          final accountId = await getAccountId!();
          if (accountId != null && accountId.isNotEmpty) {
            await local!.cacheUpdated(accountId: accountId, item: responseData);
            if (lookupLocalDataSource != null && toLookupOption != null) {
              await lookupLocalDataSource!.addOrUpdateOption(
                accountId: accountId,
                module: local!.entityName,
                option: toLookupOption!(responseData),
              );
            }
          }
        } catch (_) {}
      }

      return responseData;
    } catch (error) {
      if (!errorPolicy.shouldFallback(error) ||
          local == null ||
          getAccountId == null) {
        rethrow;
      }

      final accountId = await getAccountId!();
      if (accountId == null || accountId.isEmpty) {
        rethrow;
      }

      // Xử lý cập nhật khi offline
      final currentItem = await local!.getById(accountId: accountId, id: id);
      if (currentItem == null) {
        rethrow;
      }

      final currentJson = local!.itemToJson(currentItem);
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final updatedData = <String, dynamic>{
        ...currentJson,
        ...data,
        'id': id.toString(),
        if ((currentJson['userId'] == null ||
                (currentJson['userId'] is String &&
                    (currentJson['userId'] as String).isEmpty)) &&
            (data['userId'] == null ||
                (data['userId'] is String &&
                    (data['userId'] as String).isEmpty)))
          'userId': accountId,
        'updatedAt': nowIso,
      };

      final updatedItem = local!.itemFromJson(updatedData);
      await local!.cacheUpdated(accountId: accountId, item: updatedItem);

      if (lookupLocalDataSource != null && toLookupOption != null) {
        try {
          await lookupLocalDataSource!.addOrUpdateOption(
            accountId: accountId,
            module: local!.entityName,
            option: toLookupOption!(updatedItem),
          );
        } catch (_) {}
      }

      if (syncMutationStore != null) {
        await syncMutationStore!.addMutation(
          accountId: accountId,
          mutation: SyncMutation(
            id: AppUuid.v4(),
            module: local!.entityName,
            action: SyncMutationAction.update,
            entityId: id.toString(),
            data: data,
          ),
        );
      }

      return updatedItem;
    }
  }

  Future<void> deleteById(ID id) async {
    try {
      await remote.deleteById(id);

      if (local != null && getAccountId != null) {
        try {
          final accountId = await getAccountId!();
          if (accountId != null && accountId.isNotEmpty) {
            await local!.remove(accountId: accountId, id: id);
            if (lookupLocalDataSource != null) {
              await lookupLocalDataSource!.removeOption(
                accountId: accountId,
                module: local!.entityName,
                id: id,
              );
            }
          }
        } catch (_) {}
      }
    } catch (error) {
      if (!errorPolicy.shouldFallback(error) ||
          local == null ||
          getAccountId == null) {
        rethrow;
      }

      final accountId = await getAccountId!();
      if (accountId == null || accountId.isEmpty) {
        rethrow;
      }

      // Xử lý xóa khi offline
      await local!.remove(accountId: accountId, id: id);
      if (lookupLocalDataSource != null) {
        try {
          await lookupLocalDataSource!.removeOption(
            accountId: accountId,
            module: local!.entityName,
            id: id,
          );
        } catch (_) {}
      }

      if (syncMutationStore != null) {
        await syncMutationStore!.addMutation(
          accountId: accountId,
          mutation: SyncMutation(
            id: AppUuid.v4(),
            module: local!.entityName,
            action: SyncMutationAction.delete,
            entityId: id.toString(),
          ),
        );
      }
    }
  }

  Future<void> syncNow() => _syncEngine.syncNow();

  /// Số phiếu đồng bộ đang chờ của tài khoản hiện tại (bao gồm cả phiếu đang gửi).
  Future<int> pendingMutationCount() => _syncEngine.pendingMutationCount();

  /// Số phiếu bị từ chối / lỗi đồng bộ của tài khoản hiện tại.
  Future<int> failedMutationCount() => _syncEngine.failedMutationCount();

  /// Danh sách các phiếu bị từ chối / lỗi đồng bộ của tài khoản hiện tại.
  Future<List<SyncMutation>> getFailedMutations() =>
      _syncEngine.getFailedMutations();

  /// Xoá 1 phiếu lỗi hoặc đang chờ cụ thể.
  /// Nếu [removeLocalRecord] là true và đó là phiếu create, đồng thời xoá bản ghi trong local cache.
  Future<void> discardMutation({
    required String mutationId,
    bool removeLocalRecord = true,
  }) => _syncEngine.discardMutation(
    mutationId: mutationId,
    removeLocalRecord: removeLocalRecord,
  );

  /// Thử gửi lại một phiếu đang bị lỗi (chuyển trạng thái về pending).
  Future<void> retryFailedMutation({
    required String mutationId,
    Map<String, dynamic>? updatedData,
  }) => _syncEngine.retryFailedMutation(
    mutationId: mutationId,
    updatedData: updatedData,
  );

  /// Đẩy các phiếu đang chờ lên server (chỉ push, không kéo/đối soát dữ liệu).
  /// Dùng trước khi đăng xuất để không mất thay đổi chưa gửi.
  Future<void> flushPendingMutations() => _syncEngine.flushPendingMutations();

  /// Xoá toàn bộ phiếu đang chờ của tài khoản hiện tại.
  Future<void> discardPendingMutations() =>
      _syncEngine.discardPendingMutations();
}
