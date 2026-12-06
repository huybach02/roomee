part of 'room_bloc.dart';

@immutable
abstract class RoomEvent {
  const RoomEvent();
}

class RoomLoadEvent extends RoomEvent {
  final String workspaceId;
  final Map<String, dynamic>? queryParameters;

  const RoomLoadEvent({required this.workspaceId, this.queryParameters});
}

class RoomLoadMoreEvent extends RoomEvent {
  final String workspaceId;
  final Map<String, dynamic>? queryParameters;

  const RoomLoadMoreEvent({required this.workspaceId, this.queryParameters});
}

class RoomCreateEvent extends RoomEvent {
  final String workspaceId;
  final Map<String, dynamic> data;

  const RoomCreateEvent({required this.workspaceId, required this.data});
}

class RoomUpdateEvent extends RoomEvent {
  final String workspaceId;
  final String id;
  final Map<String, dynamic> data;

  const RoomUpdateEvent({
    required this.workspaceId,
    required this.id,
    required this.data,
  });
}

class RoomDuplicateEvent extends RoomEvent {
  final String workspaceId;
  final String id;

  const RoomDuplicateEvent({required this.workspaceId, required this.id});
}

class RoomDeleteEvent extends RoomEvent {
  final String workspaceId;
  final String id;

  const RoomDeleteEvent({required this.workspaceId, required this.id});
}

class RoomRealtimePatchedEvent extends RoomEvent {
  final RealtimeListPatch<RoomModel> patch;

  const RoomRealtimePatchedEvent(this.patch);
}
