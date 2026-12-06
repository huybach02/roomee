import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/network.dart';
import 'package:roomee/utils/constanst.dart';

class StaffRemoteDataSource extends BaseService {
  StaffRemoteDataSource({super.client});

  Future<ApiResponse<PaginationModel<StaffModel>>> getStaffs(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  }) {
    return getDataAll<PaginationModel<StaffModel>>(
      '/workspaces/$workspaceId/staffs',
      queryParameters: queryParameters,
      fromJsonT: (json) {
        if (json is Map<String, dynamic>) {
          return PaginationModel.fromJson(
            json,
            (item) => StaffModel.fromJson(item as Map<String, dynamic>),
          );
        }
        if (json is List) {
          final list = json
              .map((e) => StaffModel.fromJson(e as Map<String, dynamic>))
              .toList();
          return PaginationModel<StaffModel>(
            data: list,
            total: list.length,
            page: 1,
            limit: list.length,
            totalPages: 1,
          );
        }
        return const PaginationModel<StaffModel>(
          data: [],
          total: 0,
          page: 1,
          limit: defaultPageSize,
          totalPages: 1,
        );
      },
    );
  }

  Future<ApiResponse<StaffModel>> getStaffById(
    String workspaceId,
    String id,
  ) {
    return getDataById<StaffModel>(
      '/workspaces/$workspaceId/staffs',
      id,
      fromJsonT: (json) => StaffModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<StaffModel>> createStaff(
    String workspaceId,
    Map<String, dynamic> data,
  ) {
    return postData<StaffModel>(
      '/workspaces/$workspaceId/staffs',
      data: data,
      fromJsonT: (json) => StaffModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<StaffModel>> updateStaff(
    String workspaceId,
    String id,
    Map<String, dynamic> data,
  ) {
    return putData<StaffModel>(
      '/workspaces/$workspaceId/staffs',
      id: id,
      data: data,
      fromJsonT: (json) => StaffModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<void>> deleteStaff(String workspaceId, String id) {
    return deleteData('/workspaces/$workspaceId/staffs', id: id);
  }
}
