import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/network.dart';

class AmenityRemoteDataSource extends BaseService {
  AmenityRemoteDataSource({super.client});

  Future<ApiResponse<List<AmenityModel>>> getAmenities() {
    return getDataAll<List<AmenityModel>>(
      '/amenities',
      fromJsonT: (json) => (json as List)
          .map((e) => AmenityModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
