import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/features/role/data/models/permission_catalog_model.dart';
import 'package:roomee/features/role/data/models/role_model.dart';
import 'package:roomee/features/role/data/role_remote_datasource.dart';

abstract class IRoleRepository {
  Future<PaginationModel<RoleModel>> getRoles(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  });
  Future<RoleModel> getRoleById(String workspaceId, String id);
  Future<RoleModel> createRole(String workspaceId, Map<String, dynamic> data);
  Future<RoleModel> updateRole(
    String workspaceId,
    String id,
    Map<String, dynamic> data,
  );

  Future<RoleDeleteResultModel> deleteRole(
    String workspaceId,
    String id, {
    bool force = false,
  });
  Future<List<PermissionCatalogModel>> getPermissionCatalog();
}

class RoleRepository implements IRoleRepository {
  final RoleRemoteDataSource _remoteDataSource;

  RoleRepository({RoleRemoteDataSource? remoteDataSource})
    : _remoteDataSource = remoteDataSource ?? RoleRemoteDataSource();

  T _requireData<T>(T? data) {
    if (data == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return data;
  }

  @override
  Future<PaginationModel<RoleModel>> getRoles(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final response = await _remoteDataSource.getRoles(
      workspaceId,
      queryParameters: queryParameters,
    );
    return _requireData(response.data);
  }

  @override
  Future<RoleModel> getRoleById(String workspaceId, String id) async {
    final response = await _remoteDataSource.getRoleById(workspaceId, id);
    return _requireData(response.data);
  }

  @override
  Future<RoleModel> createRole(
    String workspaceId,
    Map<String, dynamic> data,
  ) async {
    final response = await _remoteDataSource.createRole(workspaceId, data);
    return _requireData(response.data);
  }

  @override
  Future<RoleModel> updateRole(
    String workspaceId,
    String id,
    Map<String, dynamic> data,
  ) async {
    final response = await _remoteDataSource.updateRole(workspaceId, id, data);
    return _requireData(response.data);
  }

  @override
  Future<RoleDeleteResultModel> deleteRole(
    String workspaceId,
    String id, {
    bool force = false,
  }) async {
    final response = await _remoteDataSource.deleteRole(
      workspaceId,
      id,
      force: force,
    );
    return response.data ?? const RoleDeleteResultModel();
  }

  @override
  Future<List<PermissionCatalogModel>> getPermissionCatalog() async {
    final response = await _remoteDataSource.getPermissionCatalog();
    return _requireData(response.data);
  }
}
