import 'package:roomee/core/network/network.dart';
import 'package:roomee/core/permission/workspace_permission.dart';

abstract class IPermissionRepository {
  Future<List<WorkspacePermission>> fetchMyPermissions();
}

class PermissionRepository extends BaseService
    implements IPermissionRepository {
  PermissionRepository({super.client});

  @override
  Future<List<WorkspacePermission>> fetchMyPermissions() async {
    final response = await getDataAll<List<WorkspacePermission>>(
      '/auth/me/permissions',
      fromJsonT: (json) => (json as List)
          .map((e) => WorkspacePermission.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
    return response.data ?? const [];
  }
}
