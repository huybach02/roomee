import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/realtime/refresh_coalescer.dart';
import 'package:roomee/features/notification/data/notification_repository.dart';

/// Số thông báo chưa đọc của người dùng đăng nhập (global, tạo ở `MyApp`).
class NotificationBadgeCubit extends Cubit<int> {
  final INotificationRepository _repository;
  late final RefreshCoalescer _refreshCoalescer;
  StreamSubscription<RealtimeEvent>? _realtimeSub;
  StreamSubscription<void>? _resyncSub;
  bool _isActive = false;
  int _requestId = 0;

  NotificationBadgeCubit({
    INotificationRepository? repository,
    IRealtimeClient? realtimeClient,
    Duration coalescerWindow = const Duration(milliseconds: 500),
  }) : _repository = repository ?? NotificationRepository(),
       super(0) {
    _refreshCoalescer = RefreshCoalescer(refresh, window: coalescerWindow);

    if (realtimeClient != null) {
      _realtimeSub = realtimeClient
          .on(RealtimeEntity.notification)
          .listen(_handleRealtimeEvent);
      _resyncSub = realtimeClient.onResync.listen((_) {
        if (!isClosed && _isActive) _refreshCoalescer.trigger();
      });
    }
  }

  void _handleRealtimeEvent(RealtimeEvent event) {
    if (isClosed || !_isActive) return;
    final data = event.data;
    final count = data is Map ? data['unreadCount'] : null;
    if (count is int) {
      _requestId++;
      emit(count);
    } else {
      _refreshCoalescer.trigger();
    }
  }

  /// Gọi khi đăng nhập.
  Future<void> load() async {
    _isActive = true;
    await refresh();
  }

  /// Tải lại từ server (resume app, resync). Lỗi mạng → giữ số cũ.
  Future<void> refresh() async {
    if (!_isActive) return;
    final requestId = ++_requestId;
    try {
      final count = await _repository.getUnreadCount();
      if (isClosed || requestId != _requestId) return;
      emit(count);
    } catch (_) {}
  }

  /// Cập nhật ngay sau khi chính thiết bị này đánh dấu đã đọc.
  void setCount(int count) {
    if (isClosed || !_isActive) return;
    _requestId++;
    emit(count);
  }

  /// Gọi khi đăng xuất.
  void clear() {
    _isActive = false;
    _requestId++;
    emit(0);
  }

  @override
  Future<void> close() {
    _realtimeSub?.cancel();
    _resyncSub?.cancel();
    _refreshCoalescer.dispose();
    return super.close();
  }
}
