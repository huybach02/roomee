import 'package:dio/dio.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/network.dart';

class ListingRemoteDataSource extends BaseService {
  ListingRemoteDataSource({super.client});

  Future<ApiResponse<PaginationModel<ListingModel>>> getListings(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  }) {
    return getDataAll<PaginationModel<ListingModel>>(
      '/workspaces/$workspaceId/listings',
      queryParameters: queryParameters,
      fromJsonT: (json) => PaginationModel.fromJson(
        json as Map<String, dynamic>,
        (item) => ListingModel.fromJson(item as Map<String, dynamic>),
      ),
    );
  }

  Future<ApiResponse<ListingModel>> getListingById(
    String workspaceId,
    String id,
  ) {
    return getDataById<ListingModel>(
      '/workspaces/$workspaceId/listings',
      id,
      fromJsonT: (json) => ListingModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<List<ListingRoomOptionModel>>> getRoomOptions(
    String workspaceId,
  ) {
    return getDataSelect<List<ListingRoomOptionModel>>(
      '/workspaces/$workspaceId/listings/room-options',
      fromJsonT: (json) => (json as List)
          .map(
            (e) => ListingRoomOptionModel.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
    );
  }

  Future<ApiResponse<ListingRoomSourceModel>> getRoomSource(
    String workspaceId,
    String roomId,
  ) {
    return getDataById<ListingRoomSourceModel>(
      '/workspaces/$workspaceId/listings/room-source',
      roomId,
      fromJsonT: (json) =>
          ListingRoomSourceModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<ListingModel>> createListing(
    String workspaceId,
    Map<String, dynamic> data,
  ) {
    return postData<ListingModel>(
      '/workspaces/$workspaceId/listings',
      data: data,
      options: Options(receiveTimeout: const Duration(seconds: 60)),
      fromJsonT: (json) => ListingModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<ListingModel>> updateListing(
    String workspaceId,
    String id,
    Map<String, dynamic> data,
  ) {
    return putData<ListingModel>(
      '/workspaces/$workspaceId/listings',
      id: id,
      data: data,
      fromJsonT: (json) => ListingModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<ListingModel>> updateListingStatus(
    String workspaceId,
    String id,
    String status,
  ) {
    return patchData<ListingModel>(
      '/workspaces/$workspaceId/listings/$id/status',
      data: {'status': status},
      fromJsonT: (json) => ListingModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<ListingModel>> pushListing(String workspaceId, String id) {
    return postData<ListingModel>(
      '/workspaces/$workspaceId/listings/$id/push',
      fromJsonT: (json) => ListingModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<void>> deleteListing(String workspaceId, String id) {
    return deleteData('/workspaces/$workspaceId/listings', id: id);
  }
}
