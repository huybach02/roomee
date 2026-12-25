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

/// Tải tin cũ dần cho tới khi có tin [message].
class ConversationFindMessageEvent extends ConversationEvent {
  final ChatMessageModel message;

  const ConversationFindMessageEvent(this.message);
}

/// Thu hồi tin ở mọi phía.
class ConversationRecallEvent extends ConversationEvent {
  final String messageId;

  const ConversationRecallEvent(this.messageId);
}

class ConversationPinEvent extends ConversationEvent {
  final String messageId;
  final bool isPinned;

  const ConversationPinEvent(this.messageId, {required this.isPinned});
}

class ConversationPinsRefreshEvent extends ConversationEvent {
  const ConversationPinsRefreshEvent();
}

/// Đặt reaction [emoji] của [userId], null là bỏ.
class ConversationReactEvent extends ConversationEvent {
  final String messageId;
  final String? emoji;

  /// null ở phía người thuê, vì chỉ có một người thuê.
  final String? userId;

  const ConversationReactEvent(this.messageId, this.emoji, {this.userId});
}

/// Xoá tin chỉ ở phía mình.
class ConversationHideMessageEvent extends ConversationEvent {
  final String messageId;

  const ConversationHideMessageEvent(this.messageId);
}

/// Tin đã bị xoá từ một thiết bị khác của mình.
class ConversationMessageHiddenEvent extends ConversationEvent {
  final String messageId;

  const ConversationMessageHiddenEvent(this.messageId);
}

class ConversationFindCancelledEvent extends ConversationEvent {
  const ConversationFindCancelledEvent();
}

/// Người dùng đang nhìn thấy các tin mới nhất.
class ConversationSeenEvent extends ConversationEvent {
  const ConversationSeenEvent();
}

class ConversationReadsRefreshEvent extends ConversationEvent {
  const ConversationReadsRefreshEvent();
}

/// Phía bên kia vừa đọc thêm.
class ConversationReadReceivedEvent extends ConversationEvent {
  final ChatReadModel read;

  const ConversationReadReceivedEvent(this.read);
}

/// Mình đang nhập tin gửi cho phía bên kia.
class ConversationTypingEvent extends ConversationEvent {
  const ConversationTypingEvent();
}

/// Phía bên kia đang nhập.
class ConversationTypingReceivedEvent extends ConversationEvent {
  final ChatTypingModel typing;

  const ConversationTypingReceivedEvent(this.typing);
}

class ConversationTypingExpiredEvent extends ConversationEvent {
  final String userId;

  const ConversationTypingExpiredEvent(this.userId);
}

class ConversationMessageReceivedEvent extends ConversationEvent {
  final ChatMessageModel message;

  /// Tin cũ vừa thay đổi (bị thu hồi), không phải tin mới.
  final bool isUpdate;

  const ConversationMessageReceivedEvent(this.message, {this.isUpdate = false});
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
