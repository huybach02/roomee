import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/realtime/refresh_coalescer.dart';
import 'package:roomee/features/chat/data/chat_repository.dart';
import 'package:roomee/features/chat/data/models/conversation_model.dart';

class ChatWorkspaceSummaryState {
  /// null khi chưa tải được lần nào.
  final List<ChatWorkspaceSummaryModel>? items;
  final String? error;

  const ChatWorkspaceSummaryState({this.items, this.error});
}

/// Các khu trọ trong tab Nhắn tin kèm bộ đếm.
class ChatWorkspaceSummaryCubit extends Cubit<ChatWorkspaceSummaryState> {
  final IChatRepository _repository;
  late final RefreshCoalescer _refreshCoalescer;
  late final StreamSubscription<void> _localChangeSub;
  StreamSubscription<RealtimeEvent>? _realtimeSub;
  StreamSubscription<void>? _resyncSub;
  int _requestId = 0;

  ChatWorkspaceSummaryCubit({
    IChatRepository? repository,
    IRealtimeClient? realtimeClient,
    Duration coalescerWindow = const Duration(milliseconds: 500),
  }) : _repository = repository ?? ChatRepository(),
       super(const ChatWorkspaceSummaryState()) {
    _refreshCoalescer = RefreshCoalescer(load, window: coalescerWindow);
    _localChangeSub = _repository.onLocalChange.listen(
      (_) => _refreshCoalescer.trigger(),
    );
    _realtimeSub = realtimeClient
        ?.on(RealtimeEntity.conversation)
        .listen((_) => _refreshCoalescer.trigger());
    _resyncSub = realtimeClient?.onResync.listen(
      (_) => _refreshCoalescer.trigger(),
    );
  }

  /// Lỗi khi đã có dữ liệu thì giữ dữ liệu cũ.
  Future<void> load() async {
    final requestId = ++_requestId;
    if (state.error != null) emit(const ChatWorkspaceSummaryState());
    try {
      final items = await _repository.getWorkspaceSummaries();
      if (isClosed || requestId != _requestId) return;
      emit(ChatWorkspaceSummaryState(items: items));
    } catch (e) {
      if (isClosed || requestId != _requestId || state.items != null) return;
      emit(
        ChatWorkspaceSummaryState(
          error: e is ApiException ? e.message : t('errors.unexpected'),
        ),
      );
    }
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
