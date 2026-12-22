part of 'conversation_bloc.dart';

@immutable
abstract class ConversationEvent {
  const ConversationEvent();
}

class ConversationLoadEvent extends ConversationEvent {
  const ConversationLoadEvent();
}

class ConversationLoadMoreEvent extends ConversationEvent {
  const ConversationLoadMoreEvent();
}

/// Tải lại trang tin mới nhất và thông tin khu trọ khi nối lại mạng.
class ConversationRefreshEvent extends ConversationEvent {
  const ConversationRefreshEvent();
}

class ConversationSendEvent extends ConversationEvent {
  final String content;

  const ConversationSendEvent(this.content);
}

class ConversationRetryEvent extends ConversationEvent {
  final String clientId;

  const ConversationRetryEvent(this.clientId);
}

class ConversationListingRemovedEvent extends ConversationEvent {
  const ConversationListingRemovedEvent();
}

/// Người dùng đang nhìn thấy các tin mới nhất.
class ConversationSeenEvent extends ConversationEvent {
  const ConversationSeenEvent();
}

class ConversationMessageReceivedEvent extends ConversationEvent {
  final ChatMessageModel message;

  const ConversationMessageReceivedEvent(this.message);
}
