/// Quyền của vai trò: `module → action → bool` (khớp `roles.permissions` BE).
typedef RolePermissions = Map<String, Map<String, bool>>;

class RoleModel {
  final String id;
  final String workspaceId;
  final String name;
  final String? description;
  final RolePermissions permissions;
  final int assignmentCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const RoleModel({
    required this.id,
    required this.workspaceId,
    required this.name,
    this.description,
    this.permissions = const {},
    this.assignmentCount = 0,
    this.createdAt,
    this.updatedAt,
  });

  /// Số action đang bật.
  int get grantedCount => permissions.values.fold(
    0,
    (sum, actions) => sum + actions.values.where((v) => v).length,
  );

  factory RoleModel.fromJson(Map<String, dynamic> json) {
    final rawPermissions = json['permissions'];
    final permissions = <String, Map<String, bool>>{};
    if (rawPermissions is Map) {
      rawPermissions.forEach((module, actions) {
        if (actions is Map) {
          permissions[module.toString()] = {
            for (final entry in actions.entries)
              entry.key.toString(): entry.value == true,
          };
        }
      });
    }

    return RoleModel(
      id: json['id']?.toString() ?? '',
      workspaceId: json['workspaceId']?.toString() ?? '',
      name: json['name'] as String? ?? '',
      description: json['description'] as String?,
      permissions: permissions,
      assignmentCount: (json['assignmentCount'] as num?)?.toInt() ?? 0,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
    );
  }
}
