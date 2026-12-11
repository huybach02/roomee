part of 'role_bloc.dart';

@immutable
abstract class RoleEvent {
  const RoleEvent();
}

class RoleLoadEvent extends RoleEvent {
  final String workspaceId;
  final Map<String, dynamic>? queryParameters;

  const RoleLoadEvent({required this.workspaceId, this.queryParameters});
}

class RoleLoadMoreEvent extends RoleEvent {
  final String workspaceId;
  final Map<String, dynamic>? queryParameters;

  const RoleLoadMoreEvent({required this.workspaceId, this.queryParameters});
}

class RoleCreateEvent extends RoleEvent {
  final String workspaceId;
  final Map<String, dynamic> data;

  const RoleCreateEvent({required this.workspaceId, required this.data});
}

class RoleUpdateEvent extends RoleEvent {
  final String workspaceId;
  final String id;
  final Map<String, dynamic> data;

  const RoleUpdateEvent({
    required this.workspaceId,
    required this.id,
    required this.data,
  });
}

class RoleToggleStatusEvent extends RoleEvent {
  final String workspaceId;
  final String id;
  final bool isActive;
  final bool force;

  const RoleToggleStatusEvent({
    required this.workspaceId,
    required this.id,
    required this.isActive,
    this.force = false,
  });
}

class RoleDeleteEvent extends RoleEvent {
  final String workspaceId;
  final String id;

  final bool force;

  const RoleDeleteEvent({
    required this.workspaceId,
    required this.id,
    this.force = false,
  });
}

class RoleRealtimePatchedEvent extends RoleEvent {
  final RealtimeListPatch<RoleModel> patch;

  const RoleRealtimePatchedEvent(this.patch);
}
