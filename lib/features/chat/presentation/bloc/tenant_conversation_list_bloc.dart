import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/realtime/realtime_list_sync.dart';
import 'package:roomee/features/chat/data/chat_repository.dart';
import 'package:roomee/features/chat/data/models/conversation_model.dart';
import 'package:roomee/utils/constanst.dart';

part 'tenant_conversation_list_event.dart';
part 'tenant_conversation_list_state.dart';

class TenantConversationListBloc
    extends Bloc<TenantConversationListEvent, TenantConversationListState> {
  final IChatRepository _repository;
  late final RealtimeListSync<TenantConversationModel> _realtimeSync;
  late final StreamSubscription<void> _localChangeSub;

  TenantConversationListBloc({
    IChatRepository? repository,
    IRealtimeClient? realtimeClient,
    Duration coalescerWindow = const Duration(milliseconds: 500),
  }) : _repository = repository ?? ChatRepository(),
       super(const TenantConversationListInitial()) {
    on<TenantConversationListLoadEvent>(_onLoad);
    on<TenantConversationListLoadMoreEvent>(_onLoadMore);
    on<TenantConversationListRealtimePatchedEvent>(_onRealtimePatched);

    _realtimeSync = RealtimeListSync<TenantConversationModel>(
      realtimeClient: realtimeClient,
      entity: RealtimeEntity.conversation,
      coalescerWindow: coalescerWindow,
      reloadOnUpdate: true,
      getId: (conversation) => conversation.id,
      getUpdatedAt: (_) => null,
      getSnapshot: _currentSnapshot,
      getQueryParameters: () => null,
      fetchPage: (params) =>
          _repository.getConversations(queryParameters: params),
      fetchById: _repository.getConversationById,
      onPatch: (patch) {
        if (!isClosed) add(TenantConversationListRealtimePatchedEvent(patch));
      },
    );
    _localChangeSub = _repository.onLocalChange.listen(
      (_) => _realtimeSync.refresh(),
    );
  }

  RealtimeListSnapshot<TenantConversationModel>? _currentSnapshot() {
    final currentState = state;
    if (isClosed || currentState is! TenantConversationListLoaded) return null;
    return RealtimeListSnapshot<TenantConversationModel>(
      items: currentState.conversations,
      total: currentState.total,
      page: currentState.page,
      totalPages: currentState.totalPages,
      hasReachedMax: currentState.hasReachedMax,
    );
  }

  Future<void> _onLoad(
    TenantConversationListLoadEvent event,
    Emitter<TenantConversationListState> emit,
  ) async {
    _realtimeSync.invalidate();
    if (state is! TenantConversationListLoaded) {
      emit(const TenantConversationListLoading());
    }
    try {
      final pagination = await _repository.getConversations(
        queryParameters: {'page': 1, 'limit': defaultPageSize},
      );
      emit(
        TenantConversationListLoaded(
          conversations: pagination.data,
          total: pagination.total,
          page: pagination.page,
          totalPages: pagination.totalPages,
          hasReachedMax: pagination.hasReachedMax,
        ),
      );
    } on ApiException catch (e) {
      emit(TenantConversationListFailure(e.message));
    } catch (e) {
      emit(TenantConversationListFailure(e.toString()));
    }
  }

  Future<void> _onLoadMore(
    TenantConversationListLoadMoreEvent event,
    Emitter<TenantConversationListState> emit,
  ) async {
    final currentState = state;
    if (currentState is! TenantConversationListLoaded ||
        currentState.hasReachedMax ||
        currentState.isLoadingMore) {
      return;
    }

    _realtimeSync.invalidate();
    emit(currentState.copyWith(isLoadingMore: true));
    try {
      final pagination = await _repository.getConversations(
        queryParameters: {
          'page': currentState.page + 1,
          'limit': defaultPageSize,
        },
      );
      // Danh sách vừa được làm mới ngầm thì bỏ trang này, cuộn tiếp sẽ tải lại.
      final latest = state;
      if (latest is! TenantConversationListLoaded || !latest.isLoadingMore) {
        return;
      }
      // Tin mới đẩy cuộc trò chuyện lên đầu nên trang sau có thể lặp lại dòng đã có.
      final loadedIds = currentState.conversations.map((c) => c.id).toSet();
      emit(
        currentState.copyWith(
          conversations: [
            ...currentState.conversations,
            ...pagination.data.where((c) => !loadedIds.contains(c.id)),
          ],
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

  void _onRealtimePatched(
    TenantConversationListRealtimePatchedEvent event,
    Emitter<TenantConversationListState> emit,
  ) {
    final currentState = state;
    final snapshot = _currentSnapshot();
    if (currentState is! TenantConversationListLoaded || snapshot == null) {
      return;
    }

    final next = _realtimeSync.applyPatch(event.patch, snapshot);
    if (next == null) return;

    emit(
      TenantConversationListLoaded(
        conversations: next.items,
        total: next.total,
        page: next.page,
        totalPages: next.totalPages,
        hasReachedMax: next.hasReachedMax,
        isLoadingMore:
            currentState.isLoadingMore &&
            event.patch is! RealtimeReplaceSnapshot<TenantConversationModel>,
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
