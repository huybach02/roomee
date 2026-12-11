import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/network.dart';
import 'package:roomee/features/role/data/models/permission_catalog_model.dart';
import 'package:roomee/features/role/data/models/role_model.dart';

class RoleRemoteDataSource extends BaseService {
  RoleRemoteDataSource({super.client});

  Future<ApiResponse<PaginationModel<RoleModel>>> getRoles(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  }) {
    return getDataAll<PaginationModel<RoleModel>>(
      '/workspaces/$workspaceId/roles',
      queryParameters: queryParameters,
      fromJsonT: (json) => PaginationModel.fromJson(
        json as Map<String, dynamic>,
        (item) => RoleModel.fromJson(item as Map<String, dynamic>),
      ),
    );
  }

  Future<ApiResponse<RoleModel>> getRoleById(String workspaceId, String id) {
    return getDataById<RoleModel>(
      '/workspaces/$workspaceId/roles',
      id,
      fromJsonT: (json) => RoleModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<RoleModel>> createRole(
    String workspaceId,
    Map<String, dynamic> data,
  ) {
    return postData<RoleModel>(
      '/workspaces/$workspaceId/roles',
      data: data,
      fromJsonT: (json) => RoleModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<RoleModel>> updateRole(
    String workspaceId,
    String id,
    Map<String, dynamic> data,
  ) {
    return putData<RoleModel>(
      '/workspaces/$workspaceId/roles',
      id: id,
      data: data,
      fromJsonT: (json) => RoleModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<RoleDeleteResultModel>> deleteRole(
    String workspaceId,
    String id, {
    bool force = false,
  }) {
    return deleteData<RoleDeleteResultModel>(
      '/workspaces/$workspaceId/roles',
      id: id,
      queryParameters: force ? {'force': true} : null,
      fromJsonT: (json) =>
          RoleDeleteResultModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<List<PermissionCatalogModel>>> getPermissionCatalog() {
    return getDataAll<List<PermissionCatalogModel>>(
      '/general/permissions/catalog',
      fromJsonT: (json) => (json as List)
          .map(
            (e) => PermissionCatalogModel.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}
