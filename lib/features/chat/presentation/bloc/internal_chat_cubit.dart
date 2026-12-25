import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/internal_chat_model.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/realtime/refresh_coalescer.dart';
import 'package:roomee/features/chat/data/internal_chat_repository.dart';

class InternalChatState {
  /// null khi chưa tải được lần nào.
  final List<InternalChatWorkspaceModel>? items;
  final String? error;

  const InternalChatState({this.items, this.error});
}

/// Nhóm chung và nhân sự của các khu trọ trong mục Nội bộ.
class InternalChatCubit extends Cubit<InternalChatState> {
  /// Tin mới, hoặc nhân sự và vai trò thay đổi, đều làm đổi danh sách.
  static const _entities = [
    RealtimeEntity.internalConversation,
    RealtimeEntity.staff,
    RealtimeEntity.role,
    RealtimeEntity.permission,
  ];

  final IInternalChatRepository _repository;
  late final RefreshCoalescer _refreshCoalescer;
  final List<StreamSubscription<void>> _subs = [];
  int _requestId = 0;

  InternalChatCubit({
    IInternalChatRepository? repository,
    IRealtimeClient? realtimeClient,
    Duration coalescerWindow = const Duration(milliseconds: 500),
  }) : _repository = repository ?? InternalChatRepository(),
       super(const InternalChatState()) {
    _refreshCoalescer = RefreshCoalescer(load, window: coalescerWindow);
    for (final stream in [
      _repository.onLocalChange,
      if (realtimeClient != null) ...[
        for (final entity in _entities) realtimeClient.on(entity),
        realtimeClient.onResync,
      ],
    ]) {
      _subs.add(stream.listen((_) => _refreshCoalescer.trigger()));
    }
  }

  /// Lỗi khi đã có dữ liệu thì giữ dữ liệu cũ.
  Future<void> load() async {
    final requestId = ++_requestId;
    if (state.error != null) emit(const InternalChatState());
    try {
      final items = await _repository.getInternalWorkspaces();
      if (isClosed || requestId != _requestId) return;
      emit(InternalChatState(items: items));
    } catch (e) {
      if (isClosed || requestId != _requestId || state.items != null) return;
      emit(
        InternalChatState(
          error: e is ApiException ? e.message : t('errors.unexpected'),
        ),
      );
    }
  }

  @override
  Future<void> close() {
    for (final sub in _subs) {
      sub.cancel();
    }
    _refreshCoalescer.dispose();
    return super.close();
  }
}
