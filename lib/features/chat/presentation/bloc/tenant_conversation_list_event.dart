part of 'tenant_conversation_list_bloc.dart';

@immutable
abstract class TenantConversationListEvent {
  const TenantConversationListEvent();
}

class TenantConversationListLoadEvent extends TenantConversationListEvent {
  const TenantConversationListLoadEvent();
}

class TenantConversationListLoadMoreEvent extends TenantConversationListEvent {
  const TenantConversationListLoadMoreEvent();
}

class TenantConversationListRealtimePatchedEvent
    extends TenantConversationListEvent {
  final RealtimeListPatch<TenantConversationModel> patch;

  const TenantConversationListRealtimePatchedEvent(this.patch);
}
