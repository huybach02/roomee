import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/realtime/refresh_coalescer.dart';
import 'package:roomee/features/chat/data/chat_repository.dart';
import 'package:roomee/features/chat/data/internal_chat_repository.dart';
import 'package:roomee/core/models/chat_message_model.dart';
import 'package:roomee/core/models/conversation_model.dart';
import 'package:roomee/core/models/internal_chat_model.dart';
import 'package:roomee/features/general/data/general_repository.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

part 'conversation_event.dart';
part 'conversation_state.dart';

/// Tin nhắn của một cuộc trò chuyện, mở từ danh sách ([conversationId])
/// hoặc từ một tin đăng ([listingId]). Có [workspaceId] là xem từ phía khu trọ,
/// có [internalRepository] là chat nội bộ, còn lại là phía người thuê.
class ConversationBloc extends Bloc<ConversationEvent, ConversationState> {
  final IChatRepository _repository;
  final IInternalChatRepository? _internalRepository;
  final IImageUploadRepository _imageUploadRepository;
  final String? _listingId;
  final String? _workspaceId;
  final Duration _readDelay;
  StreamSubscription<RealtimeEvent>? _messageSub;
  StreamSubscription<void>? _resyncSub;
  final List<StreamSubscription<RealtimeEvent>> _headerSubs = [];
  List<StreamSubscription<RealtimeEvent>> _presenceSubs = const [];
  late final RefreshCoalescer _headerCoalescer;

  /// Gửi lần lượt để tin đến server đúng thứ tự người dùng bấm.
  Future<void> _sendQueue = Future.value();
  Timer? _readTimer;

  /// Còn chạy là vừa báo "đang nhập", chưa cần báo lại.
  Timer? _typingThrottle;

  /// userId → hẹn giờ ẩn dòng "đang nhập" của người đó.
  final Map<String, Timer> _typingTimers = {};
  int _lastReadSeq = 0;

  ConversationBloc({
    String? conversationId,
    this._listingId,
    this._workspaceId,
    IChatRepository? repository,
    this._internalRepository,
    IImageUploadRepository? imageUploadRepository,
    IRealtimeClient? realtimeClient,
    this._readDelay = const Duration(seconds: 1),
    Duration coalescerWindow = const Duration(milliseconds: 500),
  }) : assert(conversationId != null || _listingId != null),
       _repository = _internalRepository ?? repository ?? ChatRepository(),
       _imageUploadRepository = imageUploadRepository ?? GeneralRepository(),
       super(ConversationState(conversationId: conversationId)) {
    on<ConversationLoadEvent>(_onLoad);
    on<ConversationLoadMoreEvent>(_onLoadMore);
    on<ConversationRefreshEvent>(_onRefresh);
    on<ConversationSendEvent>(_onSend);
    on<ConversationRetryEvent>(_onRetry);
    on<ConversationListingRemovedEvent>(
      (event, emit) => emit(state.copyWith(attachedListing: () => null)),
    );
    on<ConversationFindMessageEvent>(_onFindMessage);
    on<ConversationFindCancelledEvent>(
      (event, emit) => emit(state.copyWith(findingId: () => null)),
    );
    on<ConversationRecallEvent>(
      (event, emit) => _runMessageAction(emit, (conversationId) async {
        final message = await _repository.recallMessage(
          conversationId,
          event.messageId,
          workspaceId: _workspaceId,
        );
        return (ConversationState state) => state.applyUpdate(message);
      }),
    );
    on<ConversationHideMessageEvent>(
      (event, emit) => _runMessageAction(emit, (conversationId) async {
        await _repository.hideMessage(
          conversationId,
          event.messageId,
          workspaceId: _workspaceId,
        );
        return (ConversationState state) =>
            state.removeMessage(event.messageId);
      }),
    );
    on<ConversationPinEvent>(
      (event, emit) => _runMessageAction(emit, (conversationId) async {
        final [message, ...notices] = await _repository.setPinned(
          conversationId,
          event.messageId,
          isPinned: event.isPinned,
          workspaceId: _workspaceId,
        );
        return (ConversationState state) =>
            state.applyUpdate(message).mergeMessages(notices);
      }),
    );
    on<ConversationPinsRefreshEvent>(_onPinsRefresh);
    on<ConversationReactEvent>(_onReact);
    on<ConversationMessageHiddenEvent>(
      (event, emit) => emit(state.removeMessage(event.messageId)),
    );
    on<ConversationSeenEvent>(_onSeen);
    on<ConversationMessageReceivedEvent>(_onMessageReceived);
    on<ConversationReadsRefreshEvent>(_onReadsRefresh);
    on<ConversationReadReceivedEvent>(
      (event, emit) => emit(state.mergeReads([event.read])),
    );
    on<ConversationTypingEvent>(_onTyping);
    on<ConversationTypingReceivedEvent>(_onTypingReceived);
    on<ConversationTypingExpiredEvent>(
      (event, emit) => emit(state.removeTyping(event.userId)),
    );
    on<ConversationHeaderRefreshEvent>(_onHeaderRefresh);
    on<ConversationJoinEvent>(
      (event, emit) => _runMemberAction(emit, _repository.join),
    );
    on<ConversationLeaveEvent>(
      (event, emit) => _runMemberAction(emit, _repository.leave),
    );
    on<ConversationRemoveMemberEvent>(
      (event, emit) => _runMemberAction(
        emit,
        (workspaceId, id) =>
            _repository.removeMember(workspaceId, id, event.userId),
      ),
    );

    _headerCoalescer = RefreshCoalescer(() async {
      if (!isClosed) add(const ConversationHeaderRefreshEvent());
    }, window: coalescerWindow);

    if (realtimeClient != null) {
      _messageSub = realtimeClient.on(RealtimeEntity.chatMessage).listen((
        event,
      ) {
        if (isClosed) return;
        final id = event.id;
        if (event.action == RealtimeAction.deleted && id != null) {
          add(ConversationMessageHiddenEvent(id));
          return;
        }
        final data = event.data;
        if (data is! Map) return;
        add(
          ConversationMessageReceivedEvent(
            ChatMessageModel.fromJson(Map<String, dynamic>.from(data)),
            isUpdate: event.action == RealtimeAction.updated,
          ),
        );
      });
      _presenceSubs = [
        _listenPresence(
          realtimeClient,
          RealtimeEntity.chatRead,
          (data) => ConversationReadReceivedEvent(ChatReadModel.fromJson(data)),
        ),
        _listenPresence(
          realtimeClient,
          RealtimeEntity.chatTyping,
          (data) =>
              ConversationTypingReceivedEvent(ChatTypingModel.fromJson(data)),
        ),
      ];
      _resyncSub = realtimeClient.onResync.listen((_) {
        if (!isClosed) add(const ConversationRefreshEvent());
      });
      if (_workspaceId != null) {
        _headerSubs.add(
          realtimeClient
              .on(RealtimeEntity.conversation)
              .where((event) => event.id == state.conversationId)
              .listen((_) => _headerCoalescer.trigger()),
        );
      }
      if (_internalRepository != null) {
        // Ai còn nhắn được phụ thuộc vào nhân sự và vai trò của khu trọ.
        for (final entity in [
          RealtimeEntity.staff,
          RealtimeEntity.role,
          RealtimeEntity.permission,
        ]) {
          _headerSubs.add(
            realtimeClient
                .on(entity)
                .listen((_) => _headerCoalescer.trigger()),
          );
        }
      }
    }
  }

  /// Nghe sự kiện của riêng cuộc trò chuyện này.
  StreamSubscription<RealtimeEvent> _listenPresence(
    IRealtimeClient realtimeClient,
    String entity,
    ConversationEvent Function(Map<String, dynamic> data) toEvent,
  ) => realtimeClient.on(entity).listen((event) {
    final data = event.data;
    if (isClosed || event.id != state.conversationId || data is! Map) return;
    add(toEvent(Map<String, dynamic>.from(data)));
  });

  /// Những người nhắc được, chỉ dùng ở phía khu trọ và nhóm nội bộ.
  Future<List<ChatMentionModel>> getMentionables() =>
      _repository.getMentionables(_workspaceId, state.conversationId!);

  Future<List<ChatMessageModel>> _fetchMessages(
    String id, {
    int? before,
    int limit = chatMessagesPageSize,
  }) =>
      _repository.getMessages(
        id,
        workspaceId: _workspaceId,
        before: before,
        limit: limit,
      );

  Future<
    ({
      ChatWorkspaceModel workspace,
      WorkspaceConversationDetailModel? detail,
      InternalConversationModel? internal,
    })
  >
  _fetchHeader(String id) async {
    final internalRepository = _internalRepository;
    if (internalRepository != null) {
      final internal = await internalRepository.getInternalConversation(id);
      return (workspace: internal.workspace, detail: null, internal: internal);
    }
    final workspaceId = _workspaceId;
    if (workspaceId == null) {
      final conversation = await _repository.getConversationById(id);
      return (
        workspace: conversation.workspace,
        detail: null,
        internal: null,
      );
    }
    final detail = await _repository.getWorkspaceConversationDetail(
      workspaceId,
      id,
    );
    return (workspace: detail.workspace, detail: detail, internal: null);
  }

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
      final String? conversationId;
      final ChatWorkspaceModel workspace;
      WorkspaceConversationDetailModel? detail;
      InternalConversationModel? internal;
      ListingCardModel? attachedListing;
      final listingId = _listingId;
      if (listingId != null) {
        final context = await _repository.getListingContext(listingId);
        conversationId = context.conversation?.id;
        workspace = context.workspace;
        attachedListing = context.attachListing ? context.listingCard : null;
      } else {
        conversationId = state.conversationId!;
        (:workspace, :detail, :internal) = await _fetchHeader(
          conversationId,
        );
      }

      if (conversationId != null) {
        // Gán trước khi tải tin để không bỏ sót tin realtime đến trong lúc tải.
        emit(state.copyWith(conversationId: conversationId));
      }
      final messages = conversationId != null
          ? await _fetchMessages(conversationId)
          : const <ChatMessageModel>[];
      emit(
        state
            .mergeMessages(messages)
            .copyWith(
              status: ConversationStatus.loaded,
              workspace: workspace,
              detail: detail,
              internal: internal,
              attachedListing: () => attachedListing,
              hasReachedMax: messages.length < chatMessagesPageSize,
            ),
      );
      if (!isClosed) {
        add(const ConversationPinsRefreshEvent());
        add(const ConversationReadsRefreshEvent());
      }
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

  Future<void> _onFindMessage(
    ConversationFindMessageEvent event,
    Emitter<ConversationState> emit,
  ) async {
    final id = event.message.id;
    final conversationId = state.conversationId;
    if (conversationId == null || state.findingId == id) return;

    emit(state.copyWith(findingId: () => id, actionError: () => null));
    String? error;
    try {
      // Đã tải qua vị trí của tin mà không thấy nghĩa là mình đã xoá tin đó.
      while (!state.hasReachedMax &&
          state.messages.last.seq > event.message.seq) {
        final oldestSeq = state.messages.last.seq;
        final messages = await _fetchMessages(
          conversationId,
          before: oldestSeq,
          limit: chatFindPageSize,
        );
        if (isClosed || state.findingId != id) return;
        // Danh sách vừa đổi trong lúc tải thì trang này có thể không còn liền mạch.
        if (state.messages.last.seq != oldestSeq) continue;
        emit(
          state
              .mergeMessages(messages)
              .copyWith(hasReachedMax: messages.length < chatFindPageSize),
        );
      }
      if (!state.messages.any((m) => m.id == id)) {
        error = t('chatOriginalDeleted');
      }
    } catch (e) {
      error = e is ApiException ? e.message : t('errors.unexpected');
    }
    if (state.findingId != id) return;
    emit(state.copyWith(findingId: () => null, actionError: () => error));
  }

  Future<void> _onRefresh(
    ConversationRefreshEvent event,
    Emitter<ConversationState> emit,
  ) async {
    final conversationId = state.conversationId;
    if (state.status != ConversationStatus.loaded || conversationId == null) {
      return;
    }
    // Chụp trước khi gọi mạng: tin realtime đến trong lúc tải không được tính là đã có từ trước.
    final newestSeq = state.messages.firstOrNull?.seq ?? 0;
    try {
      final (header, messages) = await (
        _fetchHeader(conversationId),
        _fetchMessages(conversationId),
      ).wait;

      final hasGap =
          messages.length == chatMessagesPageSize &&
          messages.last.seq > newestSeq;
      // Lỡ nhiều hơn một trang thì bỏ tin cũ, cuộn lên sẽ tải lại phần ở giữa.
      final base = hasGap
          ? state.copyWith(
              messages: state.messages
                  .where((message) => message.seq > newestSeq)
                  .toList(),
              hasReachedMax: false,
            )
          : state;
      emit(
        base
            .mergeMessages(messages)
            .copyWith(
              workspace: header.workspace,
              detail: header.detail,
              internal: header.internal,
            ),
      );
      if (!isClosed) {
        add(const ConversationPinsRefreshEvent());
        add(const ConversationReadsRefreshEvent());
      }
    } catch (_) {
      // Làm mới ngầm thất bại thì giữ nguyên tin đang hiển thị
      if (_internalRepository != null && !isClosed) {
        add(const ConversationHeaderRefreshEvent());
      }
    }
  }

  Future<void> _onHeaderRefresh(
    ConversationHeaderRefreshEvent event,
    Emitter<ConversationState> emit,
  ) async {
    final conversationId = state.conversationId;
    if (state.status != ConversationStatus.loaded || conversationId == null) {
      return;
    }
    try {
      final header = await _fetchHeader(conversationId);
      emit(
        state.copyWith(
          workspace: header.workspace,
          detail: header.detail,
          internal: header.internal,
        ),
      );
    } catch (e) {
      // Làm mới ngầm thất bại thì giữ nguyên thông tin đang hiển thị
      _closeIfRemoved(e, emit);
    }
  }

  /// Không còn ở khu trọ thì ẩn ngay nội dung chat nội bộ đang mở.
  void _closeIfRemoved(Object error, Emitter<ConversationState> emit) {
    if (_internalRepository == null || error is! NotFoundException) return;
    emit(
      state.copyWith(
        status: ConversationStatus.failure,
        errorMessage: () => error.message,
      ),
    );
  }

  Future<void> _runMemberAction(
    Emitter<ConversationState> emit,
    Future<void> Function(String workspaceId, String id) action,
  ) async {
    final workspaceId = _workspaceId;
    final conversationId = state.conversationId;
    if (workspaceId == null || conversationId == null || state.isSubmitting) {
      return;
    }

    emit(state.copyWith(isSubmitting: true, actionError: () => null));
    String? error;
    try {
      await action(workspaceId, conversationId);
    } catch (e) {
      error = e is ApiException ? e.message : t('errors.unexpected');
    }
    // Lỗi cũng tải lại vì thường do thành viên vừa bị người khác thay đổi.
    await _onRefresh(const ConversationRefreshEvent(), emit);
    emit(state.copyWith(isSubmitting: false, actionError: () => error));
  }

  Future<void> _onPinsRefresh(
    ConversationPinsRefreshEvent event,
    Emitter<ConversationState> emit,
  ) async {
    final conversationId = state.conversationId;
    if (conversationId == null) return;
    try {
      final pins = await _repository.getPins(
        conversationId,
        workspaceId: _workspaceId,
      );
      emit(state.copyWith(pins: pins));
    } catch (_) {
      // Không tải được tin ghim thì vẫn chat bình thường
    }
  }

  Future<void> _onReadsRefresh(
    ConversationReadsRefreshEvent event,
    Emitter<ConversationState> emit,
  ) async {
    final conversationId = state.conversationId;
    if (conversationId == null) return;
    try {
      final reads = await _repository.getReads(
        conversationId,
        workspaceId: _workspaceId,
      );
      emit(state.mergeReads(reads));
    } catch (_) {
      // Không biết đã xem hay chưa thì vẫn chat bình thường
    }
  }

  Future<void> _onTyping(
    ConversationTypingEvent event,
    Emitter<ConversationState> emit,
  ) async {
    final conversationId = state.conversationId;
    if (conversationId == null || (_typingThrottle?.isActive ?? false)) return;
    _typingThrottle = Timer(chatTypingInterval, () {});
    try {
      await _repository.sendTyping(conversationId, workspaceId: _workspaceId);
    } catch (_) {
      // Mất tín hiệu "đang nhập" không ảnh hưởng việc gửi tin
    }
  }

  void _onTypingReceived(
    ConversationTypingReceivedEvent event,
    Emitter<ConversationState> emit,
  ) {
    final typing = event.typing;
    _typingTimers[typing.userId]?.cancel();
    _typingTimers[typing.userId] = Timer(chatTypingTimeout, () {
      if (!isClosed) add(ConversationTypingExpiredEvent(typing.userId));
    });
    emit(
      state.copyWith(
        typing: [
          for (final t in state.typing)
            if (t.userId != typing.userId) t,
          typing,
        ],
      ),
    );
  }

  /// Hiện ngay rồi mới gọi server; lỗi thì trả lại reaction cũ.
  Future<void> _onReact(
    ConversationReactEvent event,
    Emitter<ConversationState> emit,
  ) async {
    final conversationId = state.conversationId;
    final message = state.messages
        .where((m) => m.id == event.messageId)
        .firstOrNull;
    if (conversationId == null || message == null) return;

    final previous = message.reactions
        .where((r) => r.belongsTo(event.userId))
        .firstOrNull
        ?.emoji;
    ConversationState withEmoji(String? emoji) => state.setReaction(
      event.messageId,
      emoji: emoji,
      userId: event.userId,
    );

    emit(withEmoji(event.emoji).copyWith(actionError: () => null));
    try {
      final updated = await _repository.react(
        conversationId,
        event.messageId,
        event.emoji,
        workspaceId: _workspaceId,
      );
      emit(state.applyUpdate(updated));
    } catch (e) {
      emit(
        withEmoji(previous).copyWith(
          actionError: () =>
              e is ApiException ? e.message : t('errors.unexpected'),
        ),
      );
    }
  }

  Future<void> _runMessageAction(
    Emitter<ConversationState> emit,
    Future<ConversationState Function(ConversationState)> Function(
      String conversationId,
    )
    action,
  ) async {
    final conversationId = state.conversationId;
    if (conversationId == null || state.isSubmitting) return;

    emit(state.copyWith(isSubmitting: true, actionError: () => null));
    try {
      final apply = await action(conversationId);
      emit(apply(state).copyWith(isSubmitting: false));
    } catch (e) {
      emit(
        state.copyWith(
          isSubmitting: false,
          actionError: () =>
              e is ApiException ? e.message : t('errors.unexpected'),
        ),
      );
    }
  }

  void _onMessageReceived(
    ConversationMessageReceivedEvent event,
    Emitter<ConversationState> emit,
  ) {
    if (event.message.conversationId != state.conversationId) return;
    emit(
      event.isUpdate
          ? state.applyUpdate(event.message)
          : state
                .mergeMessages([event.message])
                .removeTyping(event.message.senderId),
    );
  }

  Future<void> _onSend(
    ConversationSendEvent event,
    Emitter<ConversationState> emit,
  ) {
    final message = PendingMessage(
      clientId: FunctionHelper.generateUuid(),
      content: event.content,
      mentions: event.mentions,
      images: event.images,
      replyTo: event.replyTo,
      isInternal: event.isInternal,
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
      var imagePaths = message.imagePaths;
      if (message.images.isNotEmpty && imagePaths.isEmpty) {
        final uploaded = await _imageUploadRepository.uploadImages(
          message.images,
          scope: 'message',
        );
        imagePaths = uploaded.map((image) => image.path).toList();
        // Giữ lại để gửi lỗi thì lần sau không phải tải ảnh lên nữa.
        _updatePending(
          message,
          emit,
          listing: message.listing,
          imagePaths: imagePaths,
        );
      }

      final result = conversationId == null
          ? await _repository.sendFromListing(
              _listingId!,
              content: message.content,
              clientId: clientId,
              imagePaths: imagePaths,
              replyToId: message.replyTo?.id,
            )
          : await _repository.sendMessage(
              conversationId,
              content: message.content,
              clientId: clientId,
              imagePaths: imagePaths,
              replyToId: message.replyTo?.id,
              listingId: message.listing?.listingId,
              workspaceId: _workspaceId,
              isInternal: message.isInternal,
            );
      // Gõ tiếp tin sau thì báo "đang nhập" ngay.
      _typingThrottle?.cancel();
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
      // Chủ trọ gửi tin đầu tiên thì trở thành thành viên.
      if (state.detail?.isMember == false) _headerCoalescer.trigger();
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
      // Khu trọ đã ngưng hoạt động hoặc vừa bị gỡ: tải lại để hiện đúng trạng thái.
      final isRemoved = _internalRepository != null && e is NotFoundException;
      if ((isConflict || isRemoved || e is ForbiddenException) && !isClosed) {
        add(const ConversationRefreshEvent());
      }
    }
  }

  PendingMessage? _findPending(String clientId) =>
      state.pending.where((p) => p.clientId == clientId).firstOrNull;

  void _updatePending(
    PendingMessage message,
    Emitter<ConversationState> emit, {
    required ListingCardModel? listing,
    List<String>? imagePaths,
    String? error,
  }) {
    final next = PendingMessage(
      clientId: message.clientId,
      content: message.content,
      mentions: message.mentions,
      listing: listing,
      images: message.images,
      replyTo: message.replyTo,
      isInternal: message.isInternal,
      imagePaths: imagePaths ?? message.imagePaths,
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
      await _repository.markRead(
        conversationId,
        newestSeq,
        workspaceId: _workspaceId,
      );
    } catch (_) {
      _lastReadSeq = previousSeq;
    }
  }

  @override
  Future<void> close() {
    if (_readTimer != null) unawaited(_flushRead());
    _messageSub?.cancel();
    _resyncSub?.cancel();
    _typingThrottle?.cancel();
    for (final timer in _typingTimers.values) {
      timer.cancel();
    }
    for (final sub in [..._headerSubs, ..._presenceSubs]) {
      sub.cancel();
    }
    _headerCoalescer.dispose();
    return super.close();
  }
}
