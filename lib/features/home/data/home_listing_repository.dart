import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/features/home/data/home_listing_remote_datasource.dart';
import 'package:roomee/features/home/data/models/home_listing_model.dart';

abstract class IHomeListingRepository {
  Future<PaginationModel<HomeListingModel>> getFeedListings({
    Map<String, dynamic>? queryParameters,
  });
  Future<ListingDetailModel> getFeedListingDetail(String id);
}

class HomeListingRepository implements IHomeListingRepository {
  final HomeListingRemoteDataSource _remoteDataSource;

  HomeListingRepository({HomeListingRemoteDataSource? remoteDataSource})
    : _remoteDataSource = remoteDataSource ?? HomeListingRemoteDataSource();

  @override
  Future<PaginationModel<HomeListingModel>> getFeedListings({
    Map<String, dynamic>? queryParameters,
  }) async {
    final response = await _remoteDataSource.getFeedListings(
      queryParameters: queryParameters,
    );
    final data = response.data;
    if (data == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return data;
  }

  @override
  Future<ListingDetailModel> getFeedListingDetail(String id) async {
    final response = await _remoteDataSource.getFeedListingDetail(id);
    final data = response.data;
    if (data == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return data;
  }
}
