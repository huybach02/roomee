part of 'notification_bloc.dart';

@immutable
abstract class NotificationState {
  const NotificationState();
}

class NotificationInitial extends NotificationState {
  const NotificationInitial();
}

class NotificationLoading extends NotificationState {
  const NotificationLoading();
}

class NotificationLoaded extends NotificationState {
  final List<NotificationModel> notifications;
  final int total;
  final int page;
  final int totalPages;
  final bool hasReachedMax;
  final bool isLoadingMore;

  const NotificationLoaded({
    this.notifications = const [],
    this.total = 0,
    this.page = 1,
    this.totalPages = 1,
    this.hasReachedMax = false,
    this.isLoadingMore = false,
  });

  bool get hasUnread => notifications.any((n) => !n.isRead);

  NotificationLoaded copyWith({
    List<NotificationModel>? notifications,
    int? total,
    int? page,
    int? totalPages,
    bool? hasReachedMax,
    bool? isLoadingMore,
  }) {
    return NotificationLoaded(
      notifications: notifications ?? this.notifications,
      total: total ?? this.total,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      hasReachedMax: hasReachedMax ?? this.hasReachedMax,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }
}

class NotificationFailure extends NotificationState {
  final String message;

  const NotificationFailure(this.message);
}
