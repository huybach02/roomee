part of 'workspace_bloc.dart';

@immutable
abstract class WorkspaceEvent {
  const WorkspaceEvent();
}

class WorkspaceLoadEvent extends WorkspaceEvent {
  final Map<String, dynamic>? queryParameters;

  const WorkspaceLoadEvent({this.queryParameters});
}

class WorkspaceLoadMoreEvent extends WorkspaceEvent {
  final Map<String, dynamic>? queryParameters;

  const WorkspaceLoadMoreEvent({this.queryParameters});
}

class WorkspaceCreateEvent extends WorkspaceEvent {
  final Map<String, dynamic> data;

  const WorkspaceCreateEvent(this.data);
}

class WorkspaceUpdateEvent extends WorkspaceEvent {
  final String id;
  final Map<String, dynamic> data;

  const WorkspaceUpdateEvent(this.id, this.data);
}

class WorkspaceDeleteEvent extends WorkspaceEvent {
  final String id;

  const WorkspaceDeleteEvent(this.id);
}

class WorkspaceToggleStatusEvent extends WorkspaceEvent {
  final String id;
  final int status;

  const WorkspaceToggleStatusEvent({required this.id, required this.status});
}

class WorkspaceRealtimePatchedEvent extends WorkspaceEvent {
  final RealtimeListPatch<WorkspaceModel> patch;

  const WorkspaceRealtimePatchedEvent(this.patch);
}
