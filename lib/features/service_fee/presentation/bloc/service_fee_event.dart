part of 'service_fee_bloc.dart';

sealed class ServiceFeeEvent {
  const ServiceFeeEvent();
}

class ServiceFeeLoadEvent extends ServiceFeeEvent {
  final String workspaceId;

  const ServiceFeeLoadEvent({required this.workspaceId});
}

/// Tải lại ngầm và bỏ mọi thay đổi đang sửa (banner realtime / sau `409`).
class ServiceFeeReloadEvent extends ServiceFeeEvent {
  const ServiceFeeReloadEvent();
}

/// Có thay đổi từ socket (`sync`) hoặc resync sau khi mất mạng.
class ServiceFeeRealtimeEvent extends ServiceFeeEvent {
  const ServiceFeeRealtimeEvent();
}

class ServiceFeeEnterEditEvent extends ServiceFeeEvent {
  const ServiceFeeEnterEditEvent();
}

class ServiceFeeCancelEditEvent extends ServiceFeeEvent {
  const ServiceFeeCancelEditEvent();
}

class ServiceFeeAddCardEvent extends ServiceFeeEvent {
  const ServiceFeeAddCardEvent();
}

class ServiceFeeRemoveCardEvent extends ServiceFeeEvent {
  final String key;

  const ServiceFeeRemoveCardEvent(this.key);
}

class ServiceFeeDraftChangedEvent extends ServiceFeeEvent {
  final String key;
  final String? name;
  final ServiceFeeChargeType? chargeType;
  final String? unit;
  final String? priceText;
  final String? note;
  final bool? isActive;

  const ServiceFeeDraftChangedEvent(
    this.key, {
    this.name,
    this.chargeType,
    this.unit,
    this.priceText,
    this.note,
    this.isActive,
  });
}

class ServiceFeeConfirmEvent extends ServiceFeeEvent {
  const ServiceFeeConfirmEvent();
}
