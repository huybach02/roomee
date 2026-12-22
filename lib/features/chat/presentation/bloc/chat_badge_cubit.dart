import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/realtime/refresh_coalescer.dart';
import 'package:roomee/features/chat/data/chat_repository.dart';

/// Số cuộc trò chuyện cần chú ý của người dùng đăng nhập (global, tạo ở `MyApp`).
class ChatBadgeCubit extends Cubit<int> {
  final IChatRepository _repository;
  late final RefreshCoalescer _refreshCoalescer;
  late final StreamSubscription<void> _localChangeSub;
  StreamSubscription<RealtimeEvent>? _realtimeSub;
  StreamSubscription<void>? _resyncSub;
  bool _isActive = false;
  int _requestId = 0;

  ChatBadgeCubit({
    IChatRepository? repository,
    IRealtimeClient? realtimeClient,
    Duration coalescerWindow = const Duration(milliseconds: 500),
  }) : _repository = repository ?? ChatRepository(),
       super(0) {
    _refreshCoalescer = RefreshCoalescer(refresh, window: coalescerWindow);
    _localChangeSub = _repository.onLocalChange.listen((_) => _trigger());
    _realtimeSub = realtimeClient
        ?.on(RealtimeEntity.conversation)
        .listen((_) => _trigger());
    _resyncSub = realtimeClient?.onResync.listen((_) => _trigger());
  }

  void _trigger() {
    if (!isClosed && _isActive) _refreshCoalescer.trigger();
  }

  /// Gọi khi đăng nhập.
  Future<void> load() async {
    _isActive = true;
    await refresh();
  }

  /// Tải lại từ server. Lỗi mạng → giữ số cũ.
  Future<void> refresh() async {
    if (!_isActive) return;
    final requestId = ++_requestId;
    try {
      final count = await _repository.getBadge();
      if (isClosed || requestId != _requestId) return;
      emit(count);
    } catch (_) {}
  }

  /// Gọi khi đăng xuất.
  void clear() {
    _isActive = false;
    _requestId++;
    emit(0);
  }

  @override
  Future<void> close() {
    _localChangeSub.cancel();
    _realtimeSub?.cancel();
    _resyncSub?.cancel();
    _refreshCoalescer.dispose();
    return super.close();
  }
}
