class NotificationWorkspaceModel {
  final String id;
  final String name;
  final String code;
  final String? icon;
  final String? color;
  final bool isDeleted;

  const NotificationWorkspaceModel({
    required this.id,
    required this.name,
    required this.code,
    this.icon,
    this.color,
    this.isDeleted = false,
  });

  factory NotificationWorkspaceModel.fromJson(Map<String, dynamic> json) {
    return NotificationWorkspaceModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      icon: json['icon']?.toString(),
      color: json['color']?.toString(),
      isDeleted: json['isDeleted'] == true,
    );
  }
}

/// `title` / `body` đã được backend dịch theo ngôn ngữ của request.
class NotificationModel {
  final String id;
  final String type;
  final String title;
  final String body;
  final String? entityId;
  final NotificationWorkspaceModel? workspace;
  final bool isRead;
  final DateTime? createdAt;

  const NotificationModel({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    this.entityId,
    this.workspace,
    this.isRead = false,
    this.createdAt,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      entityId: json['entityId']?.toString(),
      workspace: json['workspace'] is Map<String, dynamic>
          ? NotificationWorkspaceModel.fromJson(
              json['workspace'] as Map<String, dynamic>,
            )
          : null,
      isRead: json['isRead'] == true,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
    );
  }

  NotificationModel copyWith({bool? isRead}) {
    return NotificationModel(
      id: id,
      type: type,
      title: title,
      body: body,
      entityId: entityId,
      workspace: workspace,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt,
    );
  }
}
