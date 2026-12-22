part of 'conversation_list_bloc.dart';

@immutable
abstract class ConversationListEvent {
  const ConversationListEvent();
}

class ConversationListLoadEvent extends ConversationListEvent {
  /// Bộ lọc mới; null là giữ bộ lọc đang dùng.
  final Map<String, dynamic>? query;

  const ConversationListLoadEvent({this.query});
}

class ConversationListLoadMoreEvent extends ConversationListEvent {
  const ConversationListLoadMoreEvent();
}

class ConversationListRealtimePatchedEvent<T> extends ConversationListEvent {
  final RealtimeListPatch<T> patch;

  const ConversationListRealtimePatchedEvent(this.patch);
}
