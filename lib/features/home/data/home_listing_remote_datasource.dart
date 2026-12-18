import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/network.dart';
import 'package:roomee/features/home/data/models/home_listing_model.dart';

class HomeListingRemoteDataSource extends BaseService {
  HomeListingRemoteDataSource({super.client});

  Future<ApiResponse<PaginationModel<HomeListingModel>>> getFeedListings({
    Map<String, dynamic>? queryParameters,
  }) {
    return getDataAll<PaginationModel<HomeListingModel>>(
      '/listings',
      queryParameters: queryParameters,
      fromJsonT: (json) => PaginationModel.fromJson(
        json as Map<String, dynamic>,
        (item) => HomeListingModel.fromJson(item as Map<String, dynamic>),
      ),
    );
  }

  Future<ApiResponse<ListingDetailModel>> getFeedListingDetail(String id) {
    return getDataById<ListingDetailModel>(
      '/listings',
      id,
      fromJsonT: (json) =>
          ListingDetailModel.fromJson(json as Map<String, dynamic>),
    );
  }
}
