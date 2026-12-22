import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/realtime/realtime_list_sync.dart';
import 'package:roomee/utils/constanst.dart';

part 'conversation_list_event.dart';
part 'conversation_list_state.dart';

/// Danh sách cuộc trò chuyện phân trang, dùng chung cho người thuê và khu trọ.
class ConversationListBloc<T>
    extends Bloc<ConversationListEvent, ConversationListState> {
  final Future<PaginationModel<T>> Function(Map<String, dynamic> query)
  _fetchPage;
  final String Function(T item) _getId;
  late final RealtimeListSync<T> _realtimeSync;
  late final StreamSubscription<void> _localChangeSub;
  Map<String, dynamic> _query;

  /// Bỏ kết quả của lần tải cũ khi người dùng đổi bộ lọc liên tục.
  int _loadId = 0;

  ConversationListBloc({
    required this._fetchPage,
    required this._getId,
    required Stream<void> onLocalChange,
    bool Function(RealtimeEvent event)? shouldHandle,
    this._query = const {},
    IRealtimeClient? realtimeClient,
    Duration coalescerWindow = const Duration(milliseconds: 500),
  }) : super(const ConversationListInitial()) {
    on<ConversationListLoadEvent>(_onLoad);
    on<ConversationListLoadMoreEvent>(_onLoadMore);
    on<ConversationListRealtimePatchedEvent<T>>(_onRealtimePatched);

    _realtimeSync = RealtimeListSync<T>(
      realtimeClient: realtimeClient,
      entity: RealtimeEntity.conversation,
      coalescerWindow: coalescerWindow,
      getId: _getId,
      getUpdatedAt: (_) => null,
      getSnapshot: _currentSnapshot,
      getQueryParameters: () => _query,
      fetchPage: _fetchPage,
      fetchById: null,
      shouldHandle: shouldHandle,
      onPatch: (patch) {
        if (!isClosed) add(ConversationListRealtimePatchedEvent<T>(patch));
      },
    );
    _localChangeSub = onLocalChange.listen((_) => _realtimeSync.refresh());
  }

  RealtimeListSnapshot<T>? _currentSnapshot() {
    final currentState = state;
    if (isClosed || currentState is! ConversationListLoaded<T>) return null;
    return RealtimeListSnapshot<T>(
      items: currentState.conversations,
      total: currentState.total,
      page: currentState.page,
      totalPages: currentState.totalPages,
      hasReachedMax: currentState.hasReachedMax,
    );
  }

  Future<void> _onLoad(
    ConversationListLoadEvent event,
    Emitter<ConversationListState> emit,
  ) async {
    final loadId = ++_loadId;
    _query = event.query ?? _query;
    _realtimeSync.invalidate();
    if (state is! ConversationListLoaded<T> || event.query != null) {
      emit(const ConversationListLoading());
    }
    try {
      final pagination = await _fetchPage({
        ..._query,
        'page': 1,
        'limit': defaultPageSize,
      });
      if (loadId != _loadId) return;
      emit(
        ConversationListLoaded<T>(
          conversations: pagination.data,
          total: pagination.total,
          page: pagination.page,
          totalPages: pagination.totalPages,
          hasReachedMax: pagination.hasReachedMax,
        ),
      );
    } catch (e) {
      if (loadId != _loadId) return;
      emit(
        ConversationListFailure(
          e is ApiException ? e.message : t('errors.unexpected'),
        ),
      );
    }
  }

  Future<void> _onLoadMore(
    ConversationListLoadMoreEvent event,
    Emitter<ConversationListState> emit,
  ) async {
    final currentState = state;
    if (currentState is! ConversationListLoaded<T> ||
        currentState.hasReachedMax ||
        currentState.isLoadingMore) {
      return;
    }

    final loadId = _loadId;
    _realtimeSync.invalidate();
    emit(currentState.copyWith(isLoadingMore: true));
    try {
      final pagination = await _fetchPage({
        ..._query,
        'page': currentState.page + 1,
        'limit': defaultPageSize,
      });
      // Danh sách vừa được làm mới ngầm thì bỏ trang này, cuộn tiếp sẽ tải lại.
      final latest = state;
      if (loadId != _loadId ||
          latest is! ConversationListLoaded<T> ||
          !latest.isLoadingMore) {
        return;
      }
      // Tin mới đẩy cuộc trò chuyện lên đầu nên trang sau có thể lặp lại dòng đã có.
      final loadedIds = currentState.conversations.map(_getId).toSet();
      emit(
        currentState.copyWith(
          conversations: [
            ...currentState.conversations,
            ...pagination.data.where((c) => !loadedIds.contains(_getId(c))),
          ],
          total: pagination.total,
          page: pagination.page,
          totalPages: pagination.totalPages,
          hasReachedMax: pagination.hasReachedMax,
          isLoadingMore: false,
        ),
      );
    } catch (_) {
      final latest = state;
      if (latest is ConversationListLoaded<T> && latest.isLoadingMore) {
        emit(latest.copyWith(isLoadingMore: false));
      }
    }
  }

  void _onRealtimePatched(
    ConversationListRealtimePatchedEvent<T> event,
    Emitter<ConversationListState> emit,
  ) {
    final currentState = state;
    final snapshot = _currentSnapshot();
    if (currentState is! ConversationListLoaded<T> || snapshot == null) {
      return;
    }

    final next = _realtimeSync.applyPatch(event.patch, snapshot);
    if (next == null) return;

    emit(
      ConversationListLoaded<T>(
        conversations: next.items,
        total: next.total,
        page: next.page,
        totalPages: next.totalPages,
        hasReachedMax: next.hasReachedMax,
        isLoadingMore:
            currentState.isLoadingMore &&
            event.patch is! RealtimeReplaceSnapshot<T>,
      ),
    );
  }

  @override
  Future<void> close() {
    _localChangeSub.cancel();
    _realtimeSync.dispose();
    return super.close();
  }
}
