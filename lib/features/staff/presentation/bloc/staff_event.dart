part of 'staff_bloc.dart';

@immutable
abstract class StaffEvent {
  const StaffEvent();
}

class StaffLoadEvent extends StaffEvent {
  final String workspaceId;
  final Map<String, dynamic>? queryParameters;

  const StaffLoadEvent({required this.workspaceId, this.queryParameters});
}

class StaffLoadMoreEvent extends StaffEvent {
  final String workspaceId;
  final Map<String, dynamic>? queryParameters;

  const StaffLoadMoreEvent({required this.workspaceId, this.queryParameters});
}

class StaffCreateEvent extends StaffEvent {
  final String workspaceId;
  final Map<String, dynamic> data;

  const StaffCreateEvent({required this.workspaceId, required this.data});
}

class StaffUpdateEvent extends StaffEvent {
  final String workspaceId;
  final String id;
  final Map<String, dynamic> data;

  const StaffUpdateEvent({
    required this.workspaceId,
    required this.id,
    required this.data,
  });
}

class StaffDeleteEvent extends StaffEvent {
  final String workspaceId;
  final String id;

  const StaffDeleteEvent({required this.workspaceId, required this.id});
}

class StaffRealtimePatchedEvent extends StaffEvent {
  final RealtimeListPatch<StaffModel> patch;

  const StaffRealtimePatchedEvent(this.patch);
}
