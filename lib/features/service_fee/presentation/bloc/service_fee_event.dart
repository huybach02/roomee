part of 'service_fee_bloc.dart';

sealed class ServiceFeeEvent {
  const ServiceFeeEvent();
}

class ServiceFeeLoadEvent extends ServiceFeeEvent {
  final String workspaceId;

  const ServiceFeeLoadEvent({required this.workspaceId});
}

/// Có thay đổi từ socket (`sync`) hoặc resync sau khi mất mạng.
class ServiceFeeRealtimeEvent extends ServiceFeeEvent {
  const ServiceFeeRealtimeEvent();
}
