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
}
