import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/features/notification/data/notification_remote_datasource.dart';

abstract class INotificationRepository {
  Future<PaginationModel<NotificationModel>> getNotifications({
    Map<String, dynamic>? queryParameters,
  });
  Future<NotificationModel> getNotificationById(String id);
  Future<int> getUnreadCount();

  /// Trả về số chưa đọc còn lại.
  Future<int> markRead(String id);
  Future<int> markAllRead();
  Future<void> registerDeviceToken(String fcmToken, {String? locale});
}

class NotificationRepository implements INotificationRepository {
  final NotificationRemoteDataSource _remoteDataSource;

  NotificationRepository({NotificationRemoteDataSource? remoteDataSource})
    : _remoteDataSource = remoteDataSource ?? NotificationRemoteDataSource();

  T _requireData<T>(T? data) {
    if (data == null) {
      throw ServerException(message: t('errors.invalidServerResponse'));
    }
    return data;
  }

  @override
  Future<PaginationModel<NotificationModel>> getNotifications({
    Map<String, dynamic>? queryParameters,
  }) async {
    final response = await _remoteDataSource.getNotifications(
      queryParameters: queryParameters,
    );
    return _requireData(response.data);
  }

  @override
  Future<NotificationModel> getNotificationById(String id) async {
    final response = await _remoteDataSource.getNotificationById(id);
    return _requireData(response.data);
  }

  @override
  Future<int> getUnreadCount() async {
    final response = await _remoteDataSource.getUnreadCount();
    return _requireData(response.data);
  }

  @override
  Future<int> markRead(String id) async {
    final response = await _remoteDataSource.markRead(id);
    return _requireData(response.data);
  }

  @override
  Future<int> markAllRead() async {
    final response = await _remoteDataSource.markAllRead();
    return _requireData(response.data);
  }

  @override
  Future<void> registerDeviceToken(String fcmToken, {String? locale}) async {
    await _remoteDataSource.registerDeviceToken(fcmToken, locale: locale);
  }
}
