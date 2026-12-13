import 'package:roomee/core/network/network.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_model.dart';

class ServiceFeeRemoteDataSource extends BaseService {
  ServiceFeeRemoteDataSource({super.client});

  Future<ApiResponse<List<ServiceFeeModel>>> getServiceFees(
    String workspaceId,
  ) {
    return getDataAll<List<ServiceFeeModel>>(
      '/workspaces/$workspaceId/service-fees',
      fromJsonT: (json) => (json as List<dynamic>)
          .map((e) => ServiceFeeModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
