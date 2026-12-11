import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/features/role/data/models/role_assignment_model.dart';
import 'package:roomee/features/role/data/models/role_model.dart';
import 'package:roomee/features/role/data/role_assignment_remote_datasource.dart';

abstract class IRoleAssignmentRepository {
  /// Tab "Vai trò & quyền": `workspaceId` = workspace gốc của nhân sự.
  Future<StaffRoleAssignmentsModel> getStaffRoleAssignments(
    String workspaceId,
    String staffId,
  );

  /// Người đang giữ vai trò của workspace (lọc theo `roleId`).
  Future<List<RoleAssignmentModel>> getRoleHolders(
    String workspaceId,
    String roleId,
  );

  Future<RoleAssignmentModel> updatePermissions(
    String workspaceId,
    String id,
    RolePermissions permissions,
  );

  Future<RoleAssignmentModel> resetToRole(String workspaceId, String id);

  Future<RoleAssignmentModel> assignTemporary(
    String workspaceId, {
    required String userId,
    required String roleId,
    required DateTime startsAt,
    required DateTime expiresAt,
    String? note,
  });

  Future<RoleAssignmentModel> updatePeriod(
    String workspaceId,
    String id, {
    DateTime? startsAt,
    required DateTime expiresAt,
    String? note,
  });

  Future<void> revoke(String workspaceId, String id);
}

class RoleAssignmentRepository implements IRoleAssignmentRepository {
  final RoleAssignmentRemoteDataSource _remoteDataSource;

  RoleAssignmentRepository({RoleAssignmentRemoteDataSource? remoteDataSource})
    : _remoteDataSource = remoteDataSource ?? RoleAssignmentRemoteDataSource();

  T _requireData<T>(T? data) {
    if (data == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return data;
  }

  @override
  Future<StaffRoleAssignmentsModel> getStaffRoleAssignments(
    String workspaceId,
    String staffId,
  ) async {
    final response = await _remoteDataSource.getStaffRoleAssignments(
      workspaceId,
      staffId,
    );
    return _requireData(response.data);
  }

  @override
  Future<List<RoleAssignmentModel>> getRoleHolders(
    String workspaceId,
    String roleId,
  ) async {
    final response = await _remoteDataSource.getRoleAssignments(
      workspaceId,
      queryParameters: {'roleId': roleId},
    );
    return _requireData(response.data);
  }

  @override
  Future<RoleAssignmentModel> updatePermissions(
    String workspaceId,
    String id,
    RolePermissions permissions,
  ) async {
    final response = await _remoteDataSource.updateRoleAssignment(
      workspaceId,
      id,
      {'permissions': permissions},
    );
    return _requireData(response.data);
  }

  @override
  Future<RoleAssignmentModel> assignTemporary(
    String workspaceId, {
    required String userId,
    required String roleId,
    required DateTime startsAt,
    required DateTime expiresAt,
    String? note,
  }) async {
    final response = await _remoteDataSource.createRoleAssignment(
      workspaceId,
      {
        'userId': userId,
        'roleId': roleId,
        'startsAt': startsAt.toUtc().toIso8601String(),
        'expiresAt': expiresAt.toUtc().toIso8601String(),
        'note': note,
      },
    );
    return _requireData(response.data);
  }

  @override
  Future<RoleAssignmentModel> updatePeriod(
    String workspaceId,
    String id, {
    DateTime? startsAt,
    required DateTime expiresAt,
    String? note,
  }) async {
    final response = await _remoteDataSource.updateRoleAssignment(
      workspaceId,
      id,
      {
        if (startsAt != null) 'startsAt': startsAt.toUtc().toIso8601String(),
        'expiresAt': expiresAt.toUtc().toIso8601String(),
        'note': note,
      },
    );
    return _requireData(response.data);
  }

  @override
  Future<void> revoke(String workspaceId, String id) async {
    await _remoteDataSource.deleteRoleAssignment(workspaceId, id);
  }

  @override
  Future<RoleAssignmentModel> resetToRole(String workspaceId, String id) async {
    final response = await _remoteDataSource.resetRoleAssignment(
      workspaceId,
      id,
    );
    return _requireData(response.data);
  }
}
