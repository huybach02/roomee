part of 'notification_bloc.dart';

@immutable
abstract class NotificationEvent {
  const NotificationEvent();
}

class NotificationLoadEvent extends NotificationEvent {
  const NotificationLoadEvent();
}

class NotificationLoadMoreEvent extends NotificationEvent {
  const NotificationLoadMoreEvent();
}

class NotificationMarkReadEvent extends NotificationEvent {
  final String id;

  const NotificationMarkReadEvent(this.id);
}

class NotificationMarkAllReadEvent extends NotificationEvent {
  const NotificationMarkAllReadEvent();
}

class NotificationRealtimePatchedEvent extends NotificationEvent {
  final RealtimeListPatch<NotificationModel> patch;

  const NotificationRealtimePatchedEvent(this.patch);
}
