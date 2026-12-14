import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/network.dart';
import 'package:roomee/utils/constanst.dart';

class RoomRemoteDataSource extends BaseService {
  RoomRemoteDataSource({super.client});

  Future<ApiResponse<PaginationModel<RoomModel>>> getRooms(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  }) {
    return getDataAll<PaginationModel<RoomModel>>(
      '/workspaces/$workspaceId/rooms',
      queryParameters: queryParameters,
      fromJsonT: (json) {
        if (json is Map<String, dynamic>) {
          return PaginationModel.fromJson(
            json,
            (item) => RoomModel.fromJson(item as Map<String, dynamic>),
          );
        }
        if (json is List) {
          final list = json
              .map((e) => RoomModel.fromJson(e as Map<String, dynamic>))
              .toList();
          return PaginationModel<RoomModel>(
            data: list,
            total: list.length,
            page: 1,
            limit: list.length,
            totalPages: 1,
          );
        }
        return const PaginationModel<RoomModel>(
          data: [],
          total: 0,
          page: 1,
          limit: defaultPageSize,
          totalPages: 1,
        );
      },
    );
  }

  Future<ApiResponse<List<RoomAmenitySourceModel>>> getAmenitySourceRooms(
    String workspaceId,
  ) {
    return getDataAll<List<RoomAmenitySourceModel>>(
      '/workspaces/$workspaceId/rooms/amenity-sources',
      fromJsonT: (json) => (json as List)
          .map((e) => RoomAmenitySourceModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<ApiResponse<RoomModel>> getRoomById(String workspaceId, String id) {
    return getDataById<RoomModel>(
      '/workspaces/$workspaceId/rooms',
      id,
      fromJsonT: (json) => RoomModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<RoomModel>> createRoom(
    String workspaceId,
    Map<String, dynamic> data,
  ) {
    return postData<RoomModel>(
      '/workspaces/$workspaceId/rooms',
      data: data,
      fromJsonT: (json) => RoomModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<RoomModel>> duplicateRoom(String workspaceId, String id) {
    return postData<RoomModel>(
      '/workspaces/$workspaceId/rooms/$id/duplicate',
      fromJsonT: (json) => RoomModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<RoomModel>> updateRoom(
    String workspaceId,
    String id,
    Map<String, dynamic> data,
  ) {
    return putData<RoomModel>(
      '/workspaces/$workspaceId/rooms',
      id: id,
      data: data,
      fromJsonT: (json) => RoomModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<void>> deleteRoom(String workspaceId, String id) {
    return deleteData('/workspaces/$workspaceId/rooms', id: id);
  }
}
