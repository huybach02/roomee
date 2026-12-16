part of 'listing_bloc.dart';

@immutable
abstract class ListingEvent {
  const ListingEvent();
}

class ListingLoadEvent extends ListingEvent {
  final String workspaceId;
  final Map<String, dynamic>? queryParameters;

  const ListingLoadEvent({required this.workspaceId, this.queryParameters});
}

class ListingLoadMoreEvent extends ListingEvent {
  final String workspaceId;
  final Map<String, dynamic>? queryParameters;

  const ListingLoadMoreEvent({required this.workspaceId, this.queryParameters});
}

class ListingCreateEvent extends ListingEvent {
  final String workspaceId;
  final Map<String, dynamic> data;

  const ListingCreateEvent({required this.workspaceId, required this.data});
}

class ListingUpdateEvent extends ListingEvent {
  final String workspaceId;
  final String id;
  final Map<String, dynamic> data;

  const ListingUpdateEvent({
    required this.workspaceId,
    required this.id,
    required this.data,
  });
}

/// Ẩn tin đang đăng hoặc đăng lại tin đã ẩn.
class ListingStatusEvent extends ListingEvent {
  final String workspaceId;
  final String id;
  final ListingStatus status;

  const ListingStatusEvent({
    required this.workspaceId,
    required this.id,
    required this.status,
  });
}

class ListingPushEvent extends ListingEvent {
  final String workspaceId;
  final String id;

  const ListingPushEvent({required this.workspaceId, required this.id});
}

class ListingDeleteEvent extends ListingEvent {
  final String workspaceId;
  final String id;

  const ListingDeleteEvent({required this.workspaceId, required this.id});
}

class ListingRealtimePatchedEvent extends ListingEvent {
  final RealtimeListPatch<ListingModel> patch;

  const ListingRealtimePatchedEvent(this.patch);
}
