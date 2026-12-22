part of 'conversation_bloc.dart';

enum ConversationStatus { loading, loaded, failure }

/// Tin đang chờ server xác nhận.
@immutable
class PendingMessage {
  final String clientId;
  final String content;
  final ListingCardModel? listing;

  /// Lý do gửi lỗi; null là đang gửi.
  final String? error;

  const PendingMessage({
    required this.clientId,
    required this.content,
    this.listing,
    this.error,
  });

  bool get isFailed => error != null;
}

@immutable
class ConversationState {
  final ConversationStatus status;
  final String? errorMessage;

  /// null khi mở từ tin đăng mà chưa từng nhắn khu trọ này.
  final String? conversationId;
  final ChatWorkspaceModel? workspace;

  /// Tin mới nhất trước.
  final List<ChatMessageModel> messages;

  /// Theo thứ tự gửi.
  final List<PendingMessage> pending;

  /// Thẻ tin đăng sẽ gửi kèm tin kế tiếp.
  final ListingCardModel? attachedListing;
  final bool hasReachedMax;
  final bool isLoadingMore;

  const ConversationState({
    this.status = ConversationStatus.loading,
    this.errorMessage,
    this.conversationId,
    this.workspace,
    this.messages = const [],
    this.pending = const [],
    this.attachedListing,
    this.hasReachedMax = false,
    this.isLoadingMore = false,
  });

  /// [errorMessage] và [attachedListing] nhận hàm để gán được null.
  ConversationState copyWith({
    ConversationStatus? status,
    String? Function()? errorMessage,
    String? conversationId,
    ChatWorkspaceModel? workspace,
    List<ChatMessageModel>? messages,
    List<PendingMessage>? pending,
    ListingCardModel? Function()? attachedListing,
    bool? hasReachedMax,
    bool? isLoadingMore,
  }) {
    return ConversationState(
      status: status ?? this.status,
      errorMessage: errorMessage != null ? errorMessage() : this.errorMessage,
      conversationId: conversationId ?? this.conversationId,
      workspace: workspace ?? this.workspace,
      messages: messages ?? this.messages,
      pending: pending ?? this.pending,
      attachedListing: attachedListing != null
          ? attachedListing()
          : this.attachedListing,
      hasReachedMax: hasReachedMax ?? this.hasReachedMax,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }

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
