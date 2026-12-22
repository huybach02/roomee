import 'dart:async';

import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/realtime/refresh_coalescer.dart';
import 'package:roomee/utils/constanst.dart';

class RealtimeListSnapshot<T> {
  final List<T> items;
  final int total;
  final int page;
  final int totalPages;
  final bool hasReachedMax;

  const RealtimeListSnapshot({
    required this.items,
    required this.total,
    required this.page,
    required this.totalPages,
    required this.hasReachedMax,
  });
}

sealed class RealtimeListPatch<T> {
  const RealtimeListPatch();
}

final class RealtimeReplaceSnapshot<T> extends RealtimeListPatch<T> {
  final RealtimeListSnapshot<T> snapshot;
  const RealtimeReplaceSnapshot(this.snapshot);
}

final class RealtimeUpsertItem<T> extends RealtimeListPatch<T> {
  final T item;
  const RealtimeUpsertItem(this.item);
}

final class RealtimeRemoveItem<T> extends RealtimeListPatch<T> {
  final String id;
  const RealtimeRemoveItem(this.id);
}

/// Bộ điều phối đồng bộ realtime dùng chung cho mọi màn hình danh sách phân trang.
/// Gom toàn bộ logic coalescing, chunking (<= maxPageLimit / > maxPageLimit), so version UTC và lọc scope.
class RealtimeListSync<T> {
  final String entity;
  final String Function(T item) getId;
  final DateTime? Function(T item) getUpdatedAt;
  final RealtimeListSnapshot<T>? Function() getSnapshot;
  final Map<String, dynamic>? Function() getQueryParameters;
  final Future<PaginationModel<T>> Function(Map<String, dynamic> params)
      fetchPage;
  final Future<T> Function(String id) fetchById;
  final void Function(RealtimeListPatch<T> patch) onPatch;
  final bool Function(RealtimeEvent event)? shouldHandle;

  /// Tải lại cả danh sách khi một item đổi, dùng cho danh sách có thứ tự đổi theo nội dung (chat).
  final bool reloadOnUpdate;

  late final RefreshCoalescer _refreshCoalescer;
  StreamSubscription<RealtimeEvent>? _realtimeSub;
  StreamSubscription<void>? _resyncSub;
  int _generation = 0;
  bool _disposed = false;

  RealtimeListSync({
    required IRealtimeClient? realtimeClient,
    required this.entity,
    required this.getId,
    required this.getUpdatedAt,
    required this.getSnapshot,
    required this.getQueryParameters,
    required this.fetchPage,
    required this.fetchById,
    required this.onPatch,
    this.shouldHandle,
    this.reloadOnUpdate = false,
    Duration coalescerWindow = const Duration(milliseconds: 500),
  }) {
    _refreshCoalescer = RefreshCoalescer(
      _silentRefresh,
      window: coalescerWindow,
    );

    if (realtimeClient != null) {
      _realtimeSub = realtimeClient.on(entity).listen(_handleRealtimeEvent);
      _resyncSub = realtimeClient.onResync.listen((_) {
        if (_disposed || getSnapshot() == null) return;
        _refreshCoalescer.trigger();
      });
    }
  }

  /// Vô hiệu hóa các request đồng bộ ngầm đang chạy dở khi người dùng load/loadMore thủ công.
  void invalidate() {
    _generation++;
  }

  /// Làm mới ngầm các trang đang hiển thị.
  void refresh() {
    if (_disposed || getSnapshot() == null) return;
    _refreshCoalescer.trigger();
  }

  /// Áp dụng [patch] lên [current] theo đúng trạng thái mới nhất của Bloc.
  RealtimeListSnapshot<T>? applyPatch(
    RealtimeListPatch<T> patch,
    RealtimeListSnapshot<T> current,
  ) {
    switch (patch) {
      case RealtimeReplaceSnapshot<T>(:final snapshot):
        return snapshot;
      case RealtimeRemoveItem<T>(:final id):
        final updatedList =
            current.items.where((item) => getId(item) != id).toList();
        if (updatedList.length == current.items.length) return null;
        return RealtimeListSnapshot<T>(
          items: updatedList,
          total: current.total > 0 ? current.total - 1 : 0,
          page: current.page,
          totalPages: current.totalPages,
          hasReachedMax: current.hasReachedMax,
        );
      case RealtimeUpsertItem<T>(:final item):
        final targetId = getId(item);
        bool replaced = false;
        final updatedList = current.items.map((existing) {
          if (getId(existing) == targetId) {
            replaced = true;
            return item;
          }
          return existing;
        }).toList();
        if (!replaced) return null;
        return RealtimeListSnapshot<T>(
          items: updatedList,
          total: current.total,
          page: current.page,
          totalPages: current.totalPages,
          hasReachedMax: current.hasReachedMax,
        );
    }
  }

  Future<void> _handleRealtimeEvent(RealtimeEvent event) async {
    if (_disposed) return;
    final snapshot = getSnapshot();
    if (snapshot == null) return;
    if (shouldHandle != null && !shouldHandle!(event)) return;

    final id = event.id;
    switch (event.action) {
      case RealtimeAction.deleted:
        if (id == null) return;
        onPatch(RealtimeRemoveItem<T>(id));
      case RealtimeAction.updated:
        if (reloadOnUpdate) {
          _refreshCoalescer.trigger();
          return;
        }
        if (id == null) return;
        final existing =
            snapshot.items.where((item) => getId(item) == id).firstOrNull;
        if (existing == null) return;

        final incomingVersion = event.parsedVersion;
        final localUpdatedAt = getUpdatedAt(existing)?.toUtc();
        if (incomingVersion != null &&
            localUpdatedAt != null &&
            !incomingVersion.isAfter(localUpdatedAt)) {
          return;
        }

        final generation = _generation;
        try {
          final fresh = await fetchById(id);
          if (_disposed || generation != _generation || getSnapshot() == null) {
            return;
          }
          onPatch(RealtimeUpsertItem<T>(fresh));
        } catch (_) {
          // Bỏ qua lỗi thoáng qua khi đồng bộ ngầm một item
        }
      case RealtimeAction.created:
      case RealtimeAction.bulkChanged:
        _refreshCoalescer.trigger();
    }
  }

  Future<void> _silentRefresh() async {
    if (_disposed) return;
    final currentSnapshot = getSnapshot();
    if (currentSnapshot == null) return;

    final generation = _generation;
    try {
      final baseParams = Map<String, dynamic>.from(
        getQueryParameters() ?? const {},
      );
      final pageSize =
          (baseParams['limit'] as num?)?.toInt().clamp(1, maxPageLimit) ??
              defaultPageSize;
      final loadedPages = currentSnapshot.page < 1 ? 1 : currentSnapshot.page;
      final targetCount = loadedPages * pageSize;

      final List<T> refreshedItems;
      int total;

      if (targetCount <= maxPageLimit) {
        final params = Map<String, dynamic>.from(baseParams)
          ..['page'] = 1
          ..['limit'] = targetCount;

        final pagination = await fetchPage(params);
        refreshedItems = pagination.data;
        total = pagination.total;
      } else {
        final chunks = (targetCount / maxPageLimit).ceil();
        final collected = <T>[];
        int latestTotal = currentSnapshot.total;

        for (int chunkPage = 1; chunkPage <= chunks; chunkPage++) {
          if (_disposed || generation != _generation) return;

          final params = Map<String, dynamic>.from(baseParams)
            ..['page'] = chunkPage
            ..['limit'] = maxPageLimit;

          final pagination = await fetchPage(params);
          latestTotal = pagination.total;
          collected.addAll(pagination.data);

          if (pagination.data.length < maxPageLimit ||
              collected.length >= targetCount) {
            break;
          }
        }

        refreshedItems = collected.take(targetCount).toList();
        total = latestTotal;
      }

      if (_disposed || generation != _generation || getSnapshot() == null) {
        return;
      }

      final totalPages = total == 0 ? 1 : (total / pageSize).ceil();
      final effectivePage = refreshedItems.isEmpty
          ? 1
          : (refreshedItems.length / pageSize).ceil().clamp(1, totalPages);
      final hasReachedMax = refreshedItems.length >= total;

      onPatch(
        RealtimeReplaceSnapshot<T>(
          RealtimeListSnapshot<T>(
            items: refreshedItems,
            total: total,
            page: effectivePage,
            totalPages: totalPages,
            hasReachedMax: hasReachedMax,
          ),
        ),
      );
    } catch (_) {
      // Làm mới ngầm thất bại thì giữ nguyên danh sách đang hiển thị
    }
  }

  void dispose() {
    _disposed = true;
    _realtimeSub?.cancel();
    _resyncSub?.cancel();
    _refreshCoalescer.dispose();
  }
}
