part of 'conversation_bloc.dart';

enum ConversationStatus { loading, loaded, failure }

/// Tin đang chờ server xác nhận.
@immutable
class PendingMessage {
  final String clientId;
  final String content;
  final List<ChatMentionModel> mentions;
  final ListingCardModel? listing;
  final List<File> images;
  final ChatMessageModel? replyTo;

  /// Ghi chú nội bộ.
  final bool isInternal;

  /// Đường dẫn của [images] trên server, rỗng khi chưa tải lên.
  final List<String> imagePaths;

  /// Lý do gửi lỗi; null là đang gửi.
  final String? error;

  const PendingMessage({
    required this.clientId,
    required this.content,
    this.mentions = const [],
    this.listing,
    this.images = const [],
    this.replyTo,
    this.isInternal = false,
    this.imagePaths = const [],
    this.error,
  });

  bool get isFailed => error != null;

  PendingMessage withoutReply() => PendingMessage(
    clientId: clientId,
    content: content,
    mentions: mentions,
    listing: listing,
    images: images,
    imagePaths: imagePaths,
    isInternal: isInternal,
    error: error,
  );
}

@immutable
class ConversationState {
  final ConversationStatus status;
  final String? errorMessage;

  /// null khi mở từ tin đăng mà chưa từng nhắn khu trọ này.
  final String? conversationId;
  final ChatWorkspaceModel? workspace;

  /// Chỉ có ở phía khu trọ.
  final WorkspaceConversationDetailModel? detail;

  /// Chỉ có ở chat nội bộ.
  final InternalConversationModel? internal;

  /// Tin mới nhất trước.
  final List<ChatMessageModel> messages;

  /// Tin ghim sau đứng trước, có thể chưa nằm trong [messages].
  final List<ChatMessageModel> pins;

  /// Vị trí đã đọc của những người khác.
  final List<ChatReadModel> reads;

  /// Những người khác đang nhập.
  final List<ChatTypingModel> typing;

  /// Theo thứ tự gửi.
  final List<PendingMessage> pending;

  /// Thẻ tin đăng sẽ gửi kèm tin kế tiếp.
  final ListingCardModel? attachedListing;
  final bool hasReachedMax;
  final bool isLoadingMore;

  /// Tin cũ đang được tải để cuộn tới.
  final String? findingId;

  /// Đang tham gia, rời hoặc gỡ thành viên.
  final bool isSubmitting;

  /// Lỗi của thao tác thành viên hoặc lần tìm tin cũ gần nhất.
  final String? actionError;

  const ConversationState({
    this.status = ConversationStatus.loading,
    this.errorMessage,
    this.conversationId,
    this.workspace,
    this.detail,
    this.internal,
    this.messages = const [],
    this.pins = const [],
    this.reads = const [],
    this.typing = const [],
    this.pending = const [],
    this.attachedListing,
    this.hasReachedMax = false,
    this.isLoadingMore = false,
    this.findingId,
    this.isSubmitting = false,
    this.actionError,
  });

  bool get isTenantSide => detail == null && internal == null;

  /// Các field nhận hàm để gán được null.
  ConversationState copyWith({
    ConversationStatus? status,
    String? Function()? errorMessage,
    String? conversationId,
    ChatWorkspaceModel? workspace,
    WorkspaceConversationDetailModel? detail,
    InternalConversationModel? internal,
    List<ChatMessageModel>? messages,
    List<ChatMessageModel>? pins,
    List<ChatReadModel>? reads,
    List<ChatTypingModel>? typing,
    List<PendingMessage>? pending,
    ListingCardModel? Function()? attachedListing,
    bool? hasReachedMax,
    bool? isLoadingMore,
    String? Function()? findingId,
    bool? isSubmitting,
    String? Function()? actionError,
  }) {
    return ConversationState(
      status: status ?? this.status,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
      conversationId: conversationId ?? this.conversationId,
      workspace: workspace ?? this.workspace,
      detail: detail ?? this.detail,
      internal: internal ?? this.internal,
      messages: messages ?? this.messages,
      pins: pins ?? this.pins,
      reads: reads ?? this.reads,
      typing: typing ?? this.typing,
      pending: pending ?? this.pending,
      attachedListing: attachedListing != null
          ? attachedListing()
          : this.attachedListing,
      hasReachedMax: hasReachedMax ?? this.hasReachedMax,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      findingId: findingId != null ? findingId() : this.findingId,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      actionError: actionError != null ? actionError() : this.actionError,
    );
  }

  /// Thay tin đang có bằng [message] và sửa mọi chỗ đang trích tin đó.
  /// Tin chưa tải về thì không chèn vào, để danh sách vẫn liền mạch.
  ConversationState applyUpdate(ChatMessageModel message) {
    return copyWith(
      messages: [
        for (final m in messages)
          if (m.id == message.id)
            message
          else if (m.replyTo?.id == message.id)
            m.copyWith(replyTo: message)
          else
            m,
      ],
      pins: [
        for (final p in pins)
          if (p.id != message.id) p,
        if (message.pinnedAt != null) message,
      ]..sort((a, b) => b.pinnedAt!.compareTo(a.pinnedAt!)),
      // Server từ chối trả lời tin đã thu hồi.
      pending: [
        for (final p in pending)
          p.replyTo?.id == message.id && message.isRecalled
              ? p.withoutReply()
              : p,
      ],
    );
  }

  /// Đổi reaction của một người; [userId] null là người thuê.
  ConversationState setReaction(
    String messageId, {
    required String? emoji,
    required String? userId,
  }) {
    final message = messages.where((m) => m.id == messageId).firstOrNull;
    if (message == null) return this;
    return applyUpdate(
      message.copyWith(
        reactions: [
          for (final reaction in message.reactions)
            if (!reaction.belongsTo(userId)) reaction,
          if (emoji != null)
            ChatReactionModel(
              emoji: emoji,
              userId: userId ?? '',
              isTenant: userId == null,
            ),
        ],
      ),
    );
  }

  /// Vị trí đã đọc chỉ tiến, sự kiện cũ tới muộn thì bỏ qua.
  ConversationState mergeReads(List<ChatReadModel> incoming) {
    final byUser = {for (final read in reads) read.userId: read};
    for (final read in incoming) {
      if (read.seq > (byUser[read.userId]?.seq ?? 0)) {
        byUser[read.userId] = read;
      }
    }
    return copyWith(reads: byUser.values.toList());
  }

  ConversationState removeTyping(String? userId) =>
      typing.any((t) => t.userId == userId)
      ? copyWith(typing: typing.where((t) => t.userId != userId).toList())
      : this;

  ConversationState removeMessage(String id) => copyWith(
    messages: messages.where((m) => m.id != id).toList(),
    pins: pins.where((m) => m.id != id).toList(),
  );

  /// Gộp [incoming] theo `id`, sắp theo `seq` và bỏ các tin chờ đã được xác nhận.
  ConversationState mergeMessages(List<ChatMessageModel> incoming) {
    final byId = {
      for (final message in [...messages, ...incoming]) message.id: message,
    };
    final sentIds = incoming.map((message) => message.clientId).toSet();
    return copyWith(
      messages: byId.values.toList()..sort((a, b) => b.seq.compareTo(a.seq)),
      pending: pending.where((p) => !sentIds.contains(p.clientId)).toList(),
    );
  }
}
