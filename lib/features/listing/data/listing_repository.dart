import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/features/listing/data/listing_remote_datasource.dart';

abstract class IListingRepository {
  Future<PaginationModel<ListingModel>> getListings(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  });
  Future<ListingModel> getListingById(String workspaceId, String id);
  Future<List<ListingRoomOptionModel>> getRoomOptions(String workspaceId);
  Future<ListingRoomSourceModel> getRoomSource(
    String workspaceId,
    String roomId,
  );
  Future<ListingModel> createListing(
    String workspaceId,
    Map<String, dynamic> data,
  );
  Future<ListingModel> updateListing(
    String workspaceId,
    String id,
    Map<String, dynamic> data,
  );
  Future<ListingModel> updateListingStatus(
    String workspaceId,
    String id,
    String status,
  );
  Future<ListingModel> pushListing(String workspaceId, String id);
  Future<void> deleteListing(String workspaceId, String id);
}

class ListingRepository implements IListingRepository {
  final ListingRemoteDataSource _remoteDataSource;

  ListingRepository({ListingRemoteDataSource? remoteDataSource})
    : _remoteDataSource = remoteDataSource ?? ListingRemoteDataSource();

  @override
  Future<PaginationModel<ListingModel>> getListings(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final response = await _remoteDataSource.getListings(
      workspaceId,
      queryParameters: queryParameters,
    );
    final data = response.data;
    if (data == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return data;
  }

  @override
  Future<ListingModel> getListingById(String workspaceId, String id) async {
    final response = await _remoteDataSource.getListingById(workspaceId, id);
    final data = response.data;
    if (data == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return data;
  }

  @override
  Future<List<ListingRoomOptionModel>> getRoomOptions(
    String workspaceId,
  ) async {
    final response = await _remoteDataSource.getRoomOptions(workspaceId);
    final data = response.data;
    if (data == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return data;
  }

  @override
  Future<ListingRoomSourceModel> getRoomSource(
    String workspaceId,
    String roomId,
  ) async {
    final response = await _remoteDataSource.getRoomSource(workspaceId, roomId);
    final data = response.data;
    if (data == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return data;
  }

  @override
  Future<ListingModel> createListing(
    String workspaceId,
    Map<String, dynamic> data,
  ) async {
    final response = await _remoteDataSource.createListing(workspaceId, data);
    final responseData = response.data;
    if (responseData == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return responseData;
  }

  @override
  Future<ListingModel> updateListing(
    String workspaceId,
    String id,
    Map<String, dynamic> data,
  ) async {
    final response = await _remoteDataSource.updateListing(
      workspaceId,
      id,
      data,
    );
    final responseData = response.data;
    if (responseData == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return responseData;
  }

  @override
  Future<ListingModel> updateListingStatus(
    String workspaceId,
    String id,
    String status,
  ) async {
    final response = await _remoteDataSource.updateListingStatus(
      workspaceId,
      id,
      status,
    );
    final responseData = response.data;
    if (responseData == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return responseData;
  }

  @override
  Future<ListingModel> pushListing(String workspaceId, String id) async {
    final response = await _remoteDataSource.pushListing(workspaceId, id);
    final responseData = response.data;
    if (responseData == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return responseData;
  }

  @override
  Future<void> deleteListing(String workspaceId, String id) async {
    await _remoteDataSource.deleteListing(workspaceId, id);
  }
}
