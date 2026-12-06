import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/features/staff/data/staff_remote_datasource.dart';

abstract class IStaffRepository {
  Future<PaginationModel<StaffModel>> getStaffs(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  });
  Future<StaffModel> getStaffById(String workspaceId, String id);
  Future<StaffModel> createStaff(
    String workspaceId,
    Map<String, dynamic> data,
  );
  Future<StaffModel> updateStaff(
    String workspaceId,
    String id,
    Map<String, dynamic> data,
  );
  Future<void> deleteStaff(String workspaceId, String id);
}

class StaffRepository implements IStaffRepository {
  final StaffRemoteDataSource _remoteDataSource;

  StaffRepository({StaffRemoteDataSource? remoteDataSource})
    : _remoteDataSource = remoteDataSource ?? StaffRemoteDataSource();

  @override
  Future<PaginationModel<StaffModel>> getStaffs(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final response = await _remoteDataSource.getStaffs(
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
  Future<StaffModel> getStaffById(String workspaceId, String id) async {
    final response = await _remoteDataSource.getStaffById(workspaceId, id);
    final data = response.data;
    if (data == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return data;
  }

  @override
  Future<StaffModel> createStaff(
    String workspaceId,
    Map<String, dynamic> data,
  ) async {
    final response = await _remoteDataSource.createStaff(workspaceId, data);
    final responseData = response.data;
    if (responseData == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return responseData;
  }

  @override
  Future<StaffModel> updateStaff(
    String workspaceId,
    String id,
    Map<String, dynamic> data,
  ) async {
    final response = await _remoteDataSource.updateStaff(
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
  Future<void> deleteStaff(String workspaceId, String id) async {
    await _remoteDataSource.deleteStaff(workspaceId, id);
  }
}
