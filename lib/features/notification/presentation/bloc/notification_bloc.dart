import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/realtime/realtime_list_sync.dart';
import 'package:roomee/features/notification/data/notification_repository.dart';
import 'package:roomee/features/notification/presentation/bloc/notification_badge_cubit.dart';
import 'package:roomee/utils/constanst.dart';

part 'notification_event.dart';
part 'notification_state.dart';

/// Danh sách thông báo của mọi workspace (không lọc theo workspace đang chọn).
class NotificationBloc extends Bloc<NotificationEvent, NotificationState> {
  final INotificationRepository _repository;
  final NotificationBadgeCubit? _badgeCubit;
  late final RealtimeListSync<NotificationModel> _realtimeSync;

  NotificationBloc({
    INotificationRepository? repository,
    IRealtimeClient? realtimeClient,
    this._badgeCubit,
    Duration coalescerWindow = const Duration(milliseconds: 500),
  }) : _repository = repository ?? NotificationRepository(),
       super(const NotificationInitial()) {
    on<NotificationLoadEvent>(_onLoad);
    on<NotificationLoadMoreEvent>(_onLoadMore);
    on<NotificationMarkReadEvent>(_onMarkRead);
    on<NotificationMarkAllReadEvent>(_onMarkAllRead);
    on<NotificationRealtimePatchedEvent>(_onRealtimePatched);

    _realtimeSync = RealtimeListSync<NotificationModel>(
      realtimeClient: realtimeClient,
      entity: RealtimeEntity.notification,
      coalescerWindow: coalescerWindow,
      getId: (notification) => notification.id,
      getUpdatedAt: (_) => null,
      getSnapshot: _currentSnapshot,
      getQueryParameters: () => null,
      fetchPage: (params) =>
          _repository.getNotifications(queryParameters: params),
      fetchById: _repository.getNotificationById,
      onPatch: (patch) {
        if (!isClosed) add(NotificationRealtimePatchedEvent(patch));
      },
    );
  }

  RealtimeListSnapshot<NotificationModel>? _currentSnapshot() {
    final currentState = state;
    if (isClosed || currentState is! NotificationLoaded) return null;
    return RealtimeListSnapshot<NotificationModel>(
      items: currentState.notifications,
      total: currentState.total,
      page: currentState.page,
      totalPages: currentState.totalPages,
      hasReachedMax: currentState.hasReachedMax,
    );
  }

  Future<void> _onLoad(
    NotificationLoadEvent event,
    Emitter<NotificationState> emit,
  ) async {
    _realtimeSync.invalidate();
    if (state is! NotificationLoaded) emit(const NotificationLoading());
    try {
      final pagination = await _repository.getNotifications(
        queryParameters: {'page': 1, 'limit': defaultPageSize},
      );
      emit(
        NotificationLoaded(
          notifications: pagination.data,
          total: pagination.total,
          page: pagination.page,
          totalPages: pagination.totalPages,
          hasReachedMax: pagination.hasReachedMax,
        ),
      );
    } on ApiException catch (e) {
      emit(NotificationFailure(e.message));
    } catch (e) {
      emit(NotificationFailure(e.toString()));
    }
  }

  Future<void> _onLoadMore(
    NotificationLoadMoreEvent event,
    Emitter<NotificationState> emit,
  ) async {
    final currentState = state;
    if (currentState is! NotificationLoaded ||
        currentState.hasReachedMax ||
        currentState.isLoadingMore) {
      return;
    }

    _realtimeSync.invalidate();
    emit(currentState.copyWith(isLoadingMore: true));
    try {
      final pagination = await _repository.getNotifications(
        queryParameters: {
          'page': currentState.page + 1,
          'limit': defaultPageSize,
        },
      );
      emit(
        currentState.copyWith(
          notifications: [
            ...currentState.notifications,
            ...pagination.data,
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

  /// Đánh dấu đã đọc ngay trên UI; lỗi mạng thì bỏ qua (lần tải sau sẽ đúng lại).
  Future<void> _onMarkRead(
    NotificationMarkReadEvent event,
    Emitter<NotificationState> emit,
  ) async {
    _setRead(emit, (n) => n.id == event.id);
    try {
      final unreadCount = await _repository.markRead(event.id);
      _badgeCubit?.setCount(unreadCount);
    } catch (_) {}
  }

  Future<void> _onMarkAllRead(
    NotificationMarkAllReadEvent event,
    Emitter<NotificationState> emit,
  ) async {
    _setRead(emit, (_) => true);
    try {
      final unreadCount = await _repository.markAllRead();
      _badgeCubit?.setCount(unreadCount);
    } catch (_) {}
  }

  void _setRead(
    Emitter<NotificationState> emit,
    bool Function(NotificationModel n) test,
  ) {
    final currentState = state;
    if (currentState is! NotificationLoaded) return;
    emit(
      currentState.copyWith(
        notifications: currentState.notifications
            .map((n) => !n.isRead && test(n) ? n.copyWith(isRead: true) : n)
            .toList(),
      ),
    );
  }

  void _onRealtimePatched(
    NotificationRealtimePatchedEvent event,
    Emitter<NotificationState> emit,
  ) {
    final currentState = state;
    final snapshot = _currentSnapshot();
    if (currentState is! NotificationLoaded || snapshot == null) return;

    final next = _realtimeSync.applyPatch(event.patch, snapshot);
    if (next == null) return;

    emit(
      NotificationLoaded(
        notifications: next.items,
        total: next.total,
        page: next.page,
        totalPages: next.totalPages,
        hasReachedMax: next.hasReachedMax,
        isLoadingMore:
            currentState.isLoadingMore &&
            event.patch is! RealtimeReplaceSnapshot<NotificationModel>,
      ),
    );
  }

  @override
  Future<void> close() {
    _realtimeSync.dispose();
    return super.close();
  }
}
