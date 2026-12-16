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

class ListingRealtimePatchedEvent extends ListingEvent {
  final RealtimeListPatch<ListingModel> patch;

  const ListingRealtimePatchedEvent(this.patch);
}
