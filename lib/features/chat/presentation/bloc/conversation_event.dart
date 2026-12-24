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
  final List<ChatMentionModel> mentions;
  final List<File> images;
  final ChatMessageModel? replyTo;
  final bool isInternal;

  const ConversationSendEvent(
    this.content, {
    this.mentions = const [],
    this.images = const [],
    this.replyTo,
    this.isInternal = false,
  });
}

class ConversationRetryEvent extends ConversationEvent {
  final String clientId;

  const ConversationRetryEvent(this.clientId);
}

class ConversationListingRemovedEvent extends ConversationEvent {
  const ConversationListingRemovedEvent();
}

/// Tải tin cũ dần cho tới khi có tin [messageId].
class ConversationFindMessageEvent extends ConversationEvent {
  final String messageId;

  const ConversationFindMessageEvent(this.messageId);
}

class ConversationFindCancelledEvent extends ConversationEvent {
  const ConversationFindCancelledEvent();
}

/// Người dùng đang nhìn thấy các tin mới nhất.
class ConversationSeenEvent extends ConversationEvent {
  const ConversationSeenEvent();
}

class ConversationMessageReceivedEvent extends ConversationEvent {
  final ChatMessageModel message;

  const ConversationMessageReceivedEvent(this.message);
}

/// Tải lại thông tin cuộc trò chuyện (thành viên, trạng thái khu trọ).
class ConversationHeaderRefreshEvent extends ConversationEvent {
  const ConversationHeaderRefreshEvent();
}

class ConversationJoinEvent extends ConversationEvent {
  const ConversationJoinEvent();
}

class ConversationLeaveEvent extends ConversationEvent {
  const ConversationLeaveEvent();
}

class ConversationRemoveMemberEvent extends ConversationEvent {
  final String userId;

  const ConversationRemoveMemberEvent(this.userId);
}
