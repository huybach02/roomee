import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/features/chat/data/chat_repository.dart';
import 'package:roomee/features/chat/data/models/chat_message_model.dart';
import 'package:roomee/features/chat/data/models/conversation_model.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

part 'conversation_event.dart';
part 'conversation_state.dart';

/// Tin nhắn của một cuộc trò chuyện, mở từ danh sách ([conversationId])
/// hoặc từ một tin đăng ([listingId]).
class ConversationBloc extends Bloc<ConversationEvent, ConversationState> {
  final IChatRepository _repository;
  final String? _listingId;
  final Duration _readDelay;
  StreamSubscription<RealtimeEvent>? _messageSub;
  StreamSubscription<void>? _resyncSub;

  /// Gửi lần lượt để tin đến server đúng thứ tự người dùng bấm.
  Future<void> _sendQueue = Future.value();
  Timer? _readTimer;
  int _lastReadSeq = 0;

  ConversationBloc({
    String? conversationId,
    this._listingId,
    IChatRepository? repository,
    IRealtimeClient? realtimeClient,
    this._readDelay = const Duration(seconds: 1),
  }) : assert(conversationId != null || _listingId != null),
       _repository = repository ?? ChatRepository(),
       super(ConversationState(conversationId: conversationId)) {
    on<ConversationLoadEvent>(_onLoad);
    on<ConversationLoadMoreEvent>(_onLoadMore);
    on<ConversationRefreshEvent>(_onRefresh);
    on<ConversationSendEvent>(_onSend);
    on<ConversationRetryEvent>(_onRetry);
    on<ConversationListingRemovedEvent>(
      (event, emit) => emit(state.copyWith(attachedListing: () => null)),
    );
    on<ConversationSeenEvent>(_onSeen);
    on<ConversationMessageReceivedEvent>(_onMessageReceived);

    if (realtimeClient != null) {
      _messageSub = realtimeClient.on(RealtimeEntity.chatMessage).listen((
        event,
      ) {
        final data = event.data;
        if (isClosed || data is! Map) return;
        add(
          ConversationMessageReceivedEvent(
            ChatMessageModel.fromJson(Map<String, dynamic>.from(data)),
          ),
        );
      });
      _resyncSub = realtimeClient.onResync.listen((_) {
        if (!isClosed) add(const ConversationRefreshEvent());
      });
    }
  }

  Future<List<ChatMessageModel>> _fetchMessages(String id, {int? before}) =>
      _repository.getMessages(id, before: before, limit: chatMessagesPageSize);

  Future<void> _onLoad(
    ConversationLoadEvent event,
    Emitter<ConversationState> emit,
  ) async {
    emit(
      state.copyWith(
        status: ConversationStatus.loading,
        errorMessage: () => null,
      ),
    );
    try {
      final TenantConversationModel? conversation;
      final ChatWorkspaceModel workspace;
      ListingCardModel? attachedListing;
      final listingId = _listingId;
      if (listingId != null) {
        final context = await _repository.getListingContext(listingId);
        conversation = context.conversation;
        workspace = context.workspace;
        attachedListing = context.attachListing ? context.listingCard : null;
      } else {
        conversation = await _repository.getConversationById(
          state.conversationId!,
        );
        workspace = conversation.workspace;
      }

      if (conversation != null) {
        // Gán trước khi tải tin để không bỏ sót tin realtime đến trong lúc tải.
        emit(state.copyWith(conversationId: conversation.id));
      }
      final messages = conversation != null
          ? await _fetchMessages(conversation.id)
          : const <ChatMessageModel>[];
      emit(
        state
            .mergeMessages(messages)
            .copyWith(
              status: ConversationStatus.loaded,
              workspace: workspace,
              attachedListing: () => attachedListing,
              hasReachedMax: messages.length < chatMessagesPageSize,
            ),
      );
    } catch (e) {
      emit(
        state.copyWith(
          status: ConversationStatus.failure,
          errorMessage: () =>
              e is ApiException ? e.message : t('errors.unexpected'),
        ),
      );
    }
  }

  Future<void> _onLoadMore(
    ConversationLoadMoreEvent event,
    Emitter<ConversationState> emit,
  ) async {
    final conversationId = state.conversationId;
    if (state.status != ConversationStatus.loaded ||
        conversationId == null ||
        state.messages.isEmpty ||
        state.hasReachedMax ||
        state.isLoadingMore) {
      return;
    }

    final oldestSeq = state.messages.last.seq;
    emit(state.copyWith(isLoadingMore: true));
    try {
      final messages = await _fetchMessages(conversationId, before: oldestSeq);
      // Danh sách vừa được thay bằng trang mới nhất thì trang cũ này không còn liền mạch.
      if (state.messages.last.seq != oldestSeq) {
        emit(state.copyWith(isLoadingMore: false));
        return;
      }
      emit(
        state
            .mergeMessages(messages)
            .copyWith(
              hasReachedMax: messages.length < chatMessagesPageSize,
              isLoadingMore: false,
            ),
      );
    } catch (_) {
      emit(state.copyWith(isLoadingMore: false));
    }
  }

  Future<void> _onRefresh(
    ConversationRefreshEvent event,
    Emitter<ConversationState> emit,
  ) async {
    final conversationId = state.conversationId;
    if (state.status != ConversationStatus.loaded || conversationId == null) {
      return;
    }
    try {
      final (conversation, messages) = await (
        _repository.getConversationById(conversationId),
        _fetchMessages(conversationId),
      ).wait;

      final knownIds = state.messages.map((message) => message.id).toSet();
      final hasGap =
          messages.length == chatMessagesPageSize &&
          !messages.any((message) => knownIds.contains(message.id));
      // Lỡ nhiều hơn một trang thì bỏ tin cũ, cuộn lên sẽ tải lại phần ở giữa.
      final base = hasGap
          ? state.copyWith(messages: const [], hasReachedMax: false)
          : state;
      emit(
        base
            .mergeMessages(messages)
            .copyWith(workspace: conversation.workspace),
      );
    } catch (_) {
      // Làm mới ngầm thất bại thì giữ nguyên tin đang hiển thị
    }
  }

  void _onMessageReceived(
    ConversationMessageReceivedEvent event,
    Emitter<ConversationState> emit,
  ) {
    if (event.message.conversationId != state.conversationId) return;
    emit(state.mergeMessages([event.message]));
  }

  Future<void> _onSend(
    ConversationSendEvent event,
    Emitter<ConversationState> emit,
  ) {
    final message = PendingMessage(
      clientId: FunctionHelper.generateUuid(),
      content: event.content,
      listing: state.attachedListing,
    );
    emit(
      state.copyWith(
        pending: [...state.pending, message],
        attachedListing: () => null,
      ),
    );
    return _enqueue(message.clientId, emit);
  }

  Future<void> _onRetry(
    ConversationRetryEvent event,
    Emitter<ConversationState> emit,
  ) async {
    final message = _findPending(event.clientId);
    if (message == null || !message.isFailed) return;
    _updatePending(message, emit, listing: message.listing);
    await _enqueue(event.clientId, emit);
  }

  Future<void> _enqueue(String clientId, Emitter<ConversationState> emit) =>
      _sendQueue = _sendQueue.then((_) => _deliver(clientId, emit));

  Future<void> _deliver(
    String clientId,
    Emitter<ConversationState> emit,
  ) async {
    final message = _findPending(clientId);
    if (message == null) return;

    final conversationId = state.conversationId;
    try {
      final result = conversationId == null
          ? await _repository.sendFromListing(
              _listingId!,
              content: message.content,
              clientId: clientId,
            )
          : await _repository.sendMessage(
              conversationId,
              content: message.content,
              clientId: clientId,
              listingId: message.listing?.listingId,
            );
      // Server coi người gửi đã đọc tới tin vừa gửi.
      _lastReadSeq = result.messages.fold(
        _lastReadSeq,
        (seq, message) => max(seq, message.seq),
      );
      emit(
        state
            .copyWith(conversationId: result.conversationId)
            .mergeMessages(result.messages),
      );
    } catch (e) {
      final failed = _findPending(clientId);
      if (failed == null) return;
      final isConflict = e is ApiException && e.statusCode == 409;
      // Tin đăng không còn công khai: bỏ thẻ để gửi lại được phần nội dung.
      final dropListing = isConflict && conversationId != null;
      _updatePending(
        failed,
        emit,
        listing: dropListing ? null : failed.listing,
        error: e is ApiException ? e.message : t('errors.unexpected'),
      );
      // Hoặc khu trọ đã ngưng hoạt động: tải lại để hiện đúng trạng thái.
      if (isConflict && !isClosed) add(const ConversationRefreshEvent());
    }
  }

  PendingMessage? _findPending(String clientId) =>
      state.pending.where((p) => p.clientId == clientId).firstOrNull;

  void _updatePending(
    PendingMessage message,
    Emitter<ConversationState> emit, {
    required ListingCardModel? listing,
    String? error,
  }) {
    final next = PendingMessage(
      clientId: message.clientId,
      content: message.content,
      listing: listing,
      error: error,
    );
    emit(
      state.copyWith(
        pending: state.pending
            .map((p) => p.clientId == message.clientId ? next : p)
            .toList(),
      ),
    );
  }

  void _onSeen(ConversationSeenEvent event, Emitter<ConversationState> emit) {
    _readTimer ??= Timer(_readDelay, _flushRead);
  }

  Future<void> _flushRead() async {
    _readTimer?.cancel();
    _readTimer = null;
    final conversationId = state.conversationId;
    final newestSeq = state.messages.firstOrNull?.seq ?? 0;
    if (conversationId == null || newestSeq <= _lastReadSeq) return;

    final previousSeq = _lastReadSeq;
    _lastReadSeq = newestSeq;
    try {
      await _repository.markRead(conversationId, newestSeq);
    } catch (_) {
      _lastReadSeq = previousSeq;
    }
  }

  @override
  Future<void> close() {
    if (_readTimer != null) unawaited(_flushRead());
    _messageSub?.cancel();
    _resyncSub?.cancel();
    return super.close();
  }
}
