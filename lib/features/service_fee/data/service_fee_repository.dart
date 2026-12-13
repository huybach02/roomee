import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_model.dart';
import 'package:roomee/features/service_fee/data/service_fee_remote_datasource.dart';

abstract class IServiceFeeRepository {
  Future<List<ServiceFeeModel>> getServiceFees(String workspaceId);
}

class ServiceFeeRepository implements IServiceFeeRepository {
  final ServiceFeeRemoteDataSource _remoteDataSource;

  ServiceFeeRepository({ServiceFeeRemoteDataSource? remoteDataSource})
    : _remoteDataSource = remoteDataSource ?? ServiceFeeRemoteDataSource();

  @override
  Future<List<ServiceFeeModel>> getServiceFees(String workspaceId) async {
    final response = await _remoteDataSource.getServiceFees(workspaceId);
    final data = response.data;
    if (data == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return data;
  }
}
