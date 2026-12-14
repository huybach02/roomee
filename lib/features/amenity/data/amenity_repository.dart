import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/features/amenity/data/amenity_remote_datasource.dart';

abstract class IAmenityRepository {
  Future<List<AmenityModel>> getAmenities();
}

class AmenityRepository implements IAmenityRepository {
  final AmenityRemoteDataSource _remoteDataSource;

  AmenityRepository({AmenityRemoteDataSource? remoteDataSource})
    : _remoteDataSource = remoteDataSource ?? AmenityRemoteDataSource();

  @override
  Future<List<AmenityModel>> getAmenities() async {
    final response = await _remoteDataSource.getAmenities();
    final data = response.data;
    if (data == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return data;
  }
}
