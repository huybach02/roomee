abstract final class RealtimeEventName {
  static const String sync = 'sync';
}

abstract final class RealtimeEntity {
  static const String workspace = 'workspace';
  static const String room = 'room';
  static const String staff = 'staff';
  static const String serviceFee = 'service_fee';
  static const String listing = 'listing';
  static const String role = 'role';
  static const String permission = 'permission';
  static const String notification = 'notification';
  static const String conversation = 'conversation';
  static const String chatMessage = 'chat_message';
  static const String internalConversation = 'internal_conversation';
  static const String chatRead = 'chat_read';
  static const String chatTyping = 'chat_typing';
}

abstract final class RealtimeAction {
  static const String created = 'created';
  static const String updated = 'updated';
  static const String deleted = 'deleted';
  static const String bulkChanged = 'bulk_changed';
}

class RealtimeEvent {
  final String entity;
  final String action;
  final String? id;
  final String? workspaceId;
  final String? actorId;
  final String? version;
  final DateTime? at;
  final dynamic data;

  const RealtimeEvent({
    required this.entity,
    required this.action,
    this.id,
    this.workspaceId,
    this.actorId,
    this.version,
    this.at,
    this.data,
  });

  DateTime? get parsedVersion =>
      version != null ? DateTime.tryParse(version!)?.toUtc() : null;

  factory RealtimeEvent.fromJson(Map<String, dynamic> json) {
    return RealtimeEvent(
      entity: json['entity']?.toString() ?? '',
      action: json['action']?.toString() ?? '',
      id: json['id']?.toString(),
      workspaceId: json['workspaceId']?.toString(),
      actorId: json['actorId']?.toString(),
      version: json['version']?.toString(),
      at: json['at'] != null ? DateTime.tryParse(json['at'].toString()) : null,
      data: json['data'],
    );
  }
}
