/// Quyền của vai trò: `module → action → bool` (khớp `roles.permissions` BE).
typedef RolePermissions = Map<String, Map<String, bool>>;

class RoleModel {
  final String id;
  final String workspaceId;
  final String name;
  final String? description;
  final RolePermissions permissions;
  final bool isActive;
  final int assignmentCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const RoleModel({
    required this.id,
    required this.workspaceId,
    required this.name,
    this.description,
    this.permissions = const {},
    this.isActive = true,
    this.assignmentCount = 0,
    this.createdAt,
    this.updatedAt,
  });

  RoleModel copyWith({
    String? name,
    String? description,
    RolePermissions? permissions,
    bool? isActive,
    int? assignmentCount,
    DateTime? updatedAt,
  }) {
    return RoleModel(
      id: id,
      workspaceId: workspaceId,
      name: name ?? this.name,
      description: description ?? this.description,
      permissions: permissions ?? this.permissions,
      isActive: isActive ?? this.isActive,
      assignmentCount: assignmentCount ?? this.assignmentCount,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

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
      isActive: json['isActive'] != false,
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

class RoleHolderBriefModel {
  final String userId;
  final String? fullName;
  final String email;

  /// Chỉ có ở vai trò tạm.
  final String? homeWorkspaceId;
  final String? homeWorkspaceName;
  final DateTime? startsAt;
  final DateTime? expiresAt;

  const RoleHolderBriefModel({
    required this.userId,
    this.fullName,
    required this.email,
    this.homeWorkspaceId,
    this.homeWorkspaceName,
    this.startsAt,
    this.expiresAt,
  });

  String get displayName {
    final name = fullName?.trim();
    return name != null && name.isNotEmpty ? name : email;
  }

  factory RoleHolderBriefModel.fromJson(Map<String, dynamic> json) {
    final home = json['homeWorkspace'];
    DateTime? parseDate(dynamic value) =>
        value != null ? DateTime.tryParse(value.toString())?.toLocal() : null;

    return RoleHolderBriefModel(
      userId: json['userId']?.toString() ?? '',
      fullName: json['fullName'] as String?,
      email: json['email']?.toString() ?? '',
      homeWorkspaceId: home is Map ? home['id']?.toString() : null,
      homeWorkspaceName: home is Map ? home['name']?.toString() : null,
      startsAt: parseDate(json['startsAt']),
      expiresAt: parseDate(json['expiresAt']),
    );
  }
}

class RoleHoldersModel {
  final List<RoleHolderBriefModel> primary;
  final List<RoleHolderBriefModel> temporary;

  const RoleHoldersModel({this.primary = const [], this.temporary = const []});

  int get total => primary.length + temporary.length;

  factory RoleHoldersModel.fromJson(Map<String, dynamic> json) {
    List<RoleHolderBriefModel> parse(dynamic list) => list is List
        ? list
              .whereType<Map<String, dynamic>>()
              .map(RoleHolderBriefModel.fromJson)
              .toList()
        : const [];

    return RoleHoldersModel(
      primary: parse(json['primary']),
      temporary: parse(json['temporary']),
    );
  }
}

class RoleDeleteResultModel {
  final int revokedCount;
  final int primaryRevokedCount;

  const RoleDeleteResultModel({
    this.revokedCount = 0,
    this.primaryRevokedCount = 0,
  });

  factory RoleDeleteResultModel.fromJson(Map<String, dynamic> json) {
    return RoleDeleteResultModel(
      revokedCount: (json['revokedCount'] as num?)?.toInt() ?? 0,
      primaryRevokedCount: (json['primaryRevokedCount'] as num?)?.toInt() ?? 0,
    );
  }
}
