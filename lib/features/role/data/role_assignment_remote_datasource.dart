import 'package:roomee/core/network/network.dart';
import 'package:roomee/features/role/data/models/role_assignment_model.dart';

class RoleAssignmentRemoteDataSource extends BaseService {
  RoleAssignmentRemoteDataSource({super.client});

  Future<ApiResponse<StaffRoleAssignmentsModel>> getStaffRoleAssignments(
    String workspaceId,
    String staffId,
  ) {
    return getDataAll<StaffRoleAssignmentsModel>(
      '/workspaces/$workspaceId/staffs/$staffId/role-assignments',
      fromJsonT: (json) =>
          StaffRoleAssignmentsModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<List<RoleAssignmentModel>>> getRoleAssignments(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  }) {
    return getDataAll<List<RoleAssignmentModel>>(
      '/workspaces/$workspaceId/role-assignments',
      queryParameters: queryParameters,
      fromJsonT: (json) => (json as List)
          .map((e) => RoleAssignmentModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<ApiResponse<RoleAssignmentModel>> updateRoleAssignment(
    String workspaceId,
    String id,
    Map<String, dynamic> data,
  ) {
    return putData<RoleAssignmentModel>(
      '/workspaces/$workspaceId/role-assignments',
      id: id,
      data: data,
      fromJsonT: (json) =>
          RoleAssignmentModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<RoleAssignmentModel>> createRoleAssignment(
    String workspaceId,
    Map<String, dynamic> data,
  ) {
    return postData<RoleAssignmentModel>(
      '/workspaces/$workspaceId/role-assignments',
      data: data,
      fromJsonT: (json) =>
          RoleAssignmentModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<void>> deleteRoleAssignment(
    String workspaceId,
    String id,
  ) {
    return deleteData<void>(
      '/workspaces/$workspaceId/role-assignments',
      id: id,
    );
  }

  Future<ApiResponse<RoleAssignmentModel>> resetRoleAssignment(
    String workspaceId,
    String id,
  ) {
    return postData<RoleAssignmentModel>(
      '/workspaces/$workspaceId/role-assignments/$id/reset',
      fromJsonT: (json) =>
          RoleAssignmentModel.fromJson(json as Map<String, dynamic>),
    );
  }
}
