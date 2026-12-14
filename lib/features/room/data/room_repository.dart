import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/features/room/data/room_remote_datasource.dart';

abstract class IRoomRepository {
  Future<PaginationModel<RoomModel>> getRooms(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  });
  Future<RoomModel> getRoomById(String workspaceId, String id);
  Future<List<RoomAmenitySourceModel>> getAmenitySourceRooms(String workspaceId);
  Future<RoomModel> createRoom(String workspaceId, Map<String, dynamic> data);
  Future<RoomModel> updateRoom(
    String workspaceId,
    String id,
    Map<String, dynamic> data,
  );
  Future<RoomModel> duplicateRoom(String workspaceId, String id);
  Future<void> deleteRoom(String workspaceId, String id);
}

class RoomRepository implements IRoomRepository {
  final RoomRemoteDataSource _remoteDataSource;

  RoomRepository({RoomRemoteDataSource? remoteDataSource})
    : _remoteDataSource = remoteDataSource ?? RoomRemoteDataSource();

  @override
  Future<PaginationModel<RoomModel>> getRooms(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final response = await _remoteDataSource.getRooms(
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
  Future<RoomModel> getRoomById(String workspaceId, String id) async {
    final response = await _remoteDataSource.getRoomById(workspaceId, id);
    final data = response.data;
    if (data == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return data;
  }

  @override
  Future<List<RoomAmenitySourceModel>> getAmenitySourceRooms(
    String workspaceId,
  ) async {
    final response = await _remoteDataSource.getAmenitySourceRooms(workspaceId);
    final data = response.data;
    if (data == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return data;
  }

  @override
  Future<RoomModel> createRoom(
    String workspaceId,
    Map<String, dynamic> data,
  ) async {
    final response = await _remoteDataSource.createRoom(workspaceId, data);
    final responseData = response.data;
    if (responseData == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return responseData;
  }

  @override
  Future<RoomModel> updateRoom(
    String workspaceId,
    String id,
    Map<String, dynamic> data,
  ) async {
    final response = await _remoteDataSource.updateRoom(workspaceId, id, data);
    final responseData = response.data;
    if (responseData == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return responseData;
  }

  @override
  Future<RoomModel> duplicateRoom(String workspaceId, String id) async {
    final response = await _remoteDataSource.duplicateRoom(workspaceId, id);
    final responseData = response.data;
    if (responseData == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return responseData;
  }

  @override
  Future<void> deleteRoom(String workspaceId, String id) async {
    await _remoteDataSource.deleteRoom(workspaceId, id);
  }
}
