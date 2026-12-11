/// Quyền thực tế của người dùng tại 1 workspace (`GET /auth/me/permissions`).
class WorkspacePermission {
  final String workspaceId;
  final bool isOwner;
  final Set<String> permissions;

  /// Có giá trị khi quyền ở workspace này chỉ đến từ vai trò tạm.
  final DateTime? temporaryUntil;

  const WorkspacePermission({
    required this.workspaceId,
    this.isOwner = false,
    this.permissions = const {},
    this.temporaryUntil,
  });

  bool can(String key) => isOwner || permissions.contains(key);

  factory WorkspacePermission.fromJson(Map<String, dynamic> json) {
    final until = json['temporaryUntil'] as String?;
    return WorkspacePermission(
      workspaceId: json['workspaceId'] as String,
      isOwner: json['isOwner'] as bool? ?? false,
      permissions: (json['permissions'] as List? ?? const [])
          .map((e) => e as String)
          .toSet(),
      temporaryUntil: until != null ? DateTime.tryParse(until) : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'workspaceId': workspaceId,
    'isOwner': isOwner,
    'permissions': permissions.toList(),
    'temporaryUntil': temporaryUntil?.toUtc().toIso8601String(),
  };
}
