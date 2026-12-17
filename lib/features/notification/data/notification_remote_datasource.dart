import 'package:dio/dio.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/network.dart';

class NotificationRemoteDataSource extends BaseService {
  NotificationRemoteDataSource({super.client});

  static const String _endpoint = '/notifications';

  Future<ApiResponse<PaginationModel<NotificationModel>>> getNotifications({
    Map<String, dynamic>? queryParameters,
  }) {
    return getDataAll<PaginationModel<NotificationModel>>(
      _endpoint,
      queryParameters: queryParameters,
      fromJsonT: (json) => PaginationModel.fromJson(
        json as Map<String, dynamic>,
        (item) => NotificationModel.fromJson(item as Map<String, dynamic>),
      ),
    );
  }

  Future<ApiResponse<NotificationModel>> getNotificationById(String id) {
    return getDataById<NotificationModel>(
      _endpoint,
      id,
      fromJsonT: (json) =>
          NotificationModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<int>> getUnreadCount() {
    return getDataSelect<int>(
      '$_endpoint/unread-count',
      fromJsonT: (json) => (json as Map<String, dynamic>)['count'] as int? ?? 0,
    );
  }

  Future<ApiResponse<int>> markRead(String id) {
    return patchData<int>(
      '$_endpoint/$id/read',
      fromJsonT: (json) =>
          (json as Map<String, dynamic>)['unreadCount'] as int? ?? 0,
    );
  }

  Future<ApiResponse<int>> markAllRead() {
    return patchData<int>(
      '$_endpoint/read-all',
      fromJsonT: (json) =>
          (json as Map<String, dynamic>)['unreadCount'] as int? ?? 0,
    );
  }

  Future<ApiResponse<void>> registerDeviceToken(
    String fcmToken, {
    String? locale,
  }) {
    return putData<void>(
      '$_endpoint/device-token',
      data: {'fcmToken': fcmToken},
      options: locale != null
          ? Options(headers: {'Accept-Language': locale})
          : null,
    );
  }
}
