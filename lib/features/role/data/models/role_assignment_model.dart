import 'package:roomee/features/role/data/models/role_model.dart';

/// Trạng thái 1 action trong snapshot quyền của assignment (khớp BE `{ allowed, custom }`).
class PermissionStateModel {
  final bool allowed;
  final bool custom;

  const PermissionStateModel({required this.allowed, required this.custom});
}

class WorkspaceBriefModel {
  final String id;
  final String name;
  final String code;

  const WorkspaceBriefModel({
    required this.id,
    required this.name,
    required this.code,
  });

  factory WorkspaceBriefModel.fromJson(Map<String, dynamic> json) {
    return WorkspaceBriefModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
    );
  }
}

/// Người giữ vai trò (chỉ có trong `GET /workspaces/:id/role-assignments`).
class RoleHolderUserModel {
  final String id;
  final String? fullName;
  final String email;
  final String? staffId;
  final WorkspaceBriefModel? homeWorkspace;

  const RoleHolderUserModel({
    required this.id,
    this.fullName,
    required this.email,
    this.staffId,
    this.homeWorkspace,
  });

  String get displayName {
    final name = fullName?.trim();
    return name != null && name.isNotEmpty ? name : email;
  }

  factory RoleHolderUserModel.fromJson(Map<String, dynamic> json) {
    final home = json['homeWorkspace'];
    return RoleHolderUserModel(
      id: json['id']?.toString() ?? '',
      fullName: json['fullName'] as String?,
      email: json['email']?.toString() ?? '',
      staffId: json['staffId']?.toString(),
      homeWorkspace: home is Map<String, dynamic>
          ? WorkspaceBriefModel.fromJson(home)
          : null,
    );
  }
}

/// 1 phân công vai trò (chính hoặc tạm) của nhân sự.
class RoleAssignmentModel {
  final String id;
  final bool isPrimary;
  final String status;
  final String roleId;
  final String roleName;
  final bool roleIsActive;
  final RolePermissions rolePermissions;
  final WorkspaceBriefModel workspace;
  final DateTime? startsAt;
  final DateTime? expiresAt;
  final String? note;
  final Map<String, Map<String, PermissionStateModel>> permissions;
  final RoleHolderUserModel? user;

  const RoleAssignmentModel({
    required this.id,
    required this.isPrimary,
    required this.status,
    required this.roleId,
    required this.roleName,
    this.roleIsActive = true,
    this.rolePermissions = const {},
    required this.workspace,
    this.startsAt,
    this.expiresAt,
    this.note,
    this.permissions = const {},
    this.user,
  });

  /// Quyền đang có dạng `module → action → bool` (dùng cho `PermissionMatrix`).
  RolePermissions get selection => {
    for (final entry in permissions.entries)
      entry.key: {
        for (final action in entry.value.entries)
          action.key: action.value.allowed,
      },
  };

  /// Các action đã chỉnh riêng, dạng `module.action`.
  Set<String> get customKeys => {
    for (final entry in permissions.entries)
      for (final action in entry.value.entries)
        if (action.value.custom) '${entry.key}.${action.key}',
  };

  factory RoleAssignmentModel.fromJson(Map<String, dynamic> json) {
    final role = json['role'] as Map<String, dynamic>? ?? const {};
    final rawPermissions = json['permissions'];
    final permissions = <String, Map<String, PermissionStateModel>>{};
    if (rawPermissions is Map) {
      rawPermissions.forEach((module, actions) {
        if (actions is Map) {
          permissions[module.toString()] = {
            for (final entry in actions.entries)
              if (entry.value is Map)
                entry.key.toString(): PermissionStateModel(
                  allowed: entry.value['allowed'] == true,
                  custom: entry.value['custom'] == true,
                ),
          };
        }
      });
    }
    final user = json['user'];

    return RoleAssignmentModel(
      id: json['id']?.toString() ?? '',
      isPrimary: json['isPrimary'] == true,
      status: json['status']?.toString() ?? 'active',
      roleId: role['id']?.toString() ?? '',
      roleName: role['name']?.toString() ?? '',
      roleIsActive: role['isActive'] != false,
      // Tái sử dụng parser quyền dạng boolean của RoleModel.
      rolePermissions: RoleModel.fromJson(role).permissions,
      workspace: WorkspaceBriefModel.fromJson(
        json['workspace'] as Map<String, dynamic>? ?? const {},
      ),
      startsAt: json['startsAt'] != null
          ? DateTime.tryParse(json['startsAt'].toString())
          : null,
      expiresAt: json['expiresAt'] != null
          ? DateTime.tryParse(json['expiresAt'].toString())
          : null,
      note: json['note'] as String?,
      permissions: permissions,
      user: user is Map<String, dynamic>
          ? RoleHolderUserModel.fromJson(user)
          : null,
    );
  }
}

/// Quyền thực tế (đã merge) của nhân sự tại 1 workspace.
class EffectivePermissionModel {
  final WorkspaceBriefModel workspace;
  final List<String> permissions;

  const EffectivePermissionModel({
    required this.workspace,
    required this.permissions,
  });

  factory EffectivePermissionModel.fromJson(Map<String, dynamic> json) {
    return EffectivePermissionModel(
      workspace: WorkspaceBriefModel.fromJson(
        json['workspace'] as Map<String, dynamic>? ?? const {},
      ),
      permissions: (json['permissions'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

/// Dữ liệu tab "Vai trò & quyền" của 1 nhân sự.
class StaffRoleAssignmentsModel {
  final List<EffectivePermissionModel> effective;
  final List<RoleAssignmentModel> assignments;

  const StaffRoleAssignmentsModel({
    this.effective = const [],
    this.assignments = const [],
  });

  RoleAssignmentModel? get primary =>
      assignments.where((a) => a.isPrimary).firstOrNull;

  factory StaffRoleAssignmentsModel.fromJson(Map<String, dynamic> json) {
    return StaffRoleAssignmentsModel(
      effective: (json['effective'] as List<dynamic>? ?? [])
          .map(
            (e) => EffectivePermissionModel.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
      assignments: (json['assignments'] as List<dynamic>? ?? [])
          .map((e) => RoleAssignmentModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
