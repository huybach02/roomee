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
}
