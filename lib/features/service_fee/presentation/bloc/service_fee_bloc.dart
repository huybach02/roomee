import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_model.dart';
import 'package:roomee/features/service_fee/data/service_fee_repository.dart';

part 'service_fee_event.dart';
part 'service_fee_state.dart';

class ServiceFeeBloc extends Bloc<ServiceFeeEvent, ServiceFeeState> {
  final IServiceFeeRepository _serviceFeeRepository;
  StreamSubscription<RealtimeEvent>? _realtimeSub;
  StreamSubscription<void>? _resyncSub;
  String? _workspaceId;

  ServiceFeeBloc({
    IServiceFeeRepository? repository,
    IRealtimeClient? realtimeClient,
  }) : _serviceFeeRepository = repository ?? ServiceFeeRepository(),
       super(const ServiceFeeInitial()) {
    on<ServiceFeeLoadEvent>(_onLoadRequested);
    on<ServiceFeeRealtimeEvent>(_onRealtimeRequested);

    if (realtimeClient != null) {
      _realtimeSub = realtimeClient.on(RealtimeEntity.serviceFee).listen((
        event,
      ) {
        if (!isClosed && event.workspaceId == _workspaceId) {
          add(const ServiceFeeRealtimeEvent());
        }
      });
      _resyncSub = realtimeClient.onResync.listen((_) {
        if (!isClosed) add(const ServiceFeeRealtimeEvent());
      });
    }
  }

  Future<void> _onLoadRequested(
    ServiceFeeLoadEvent event,
    Emitter<ServiceFeeState> emit,
  ) async {
    _workspaceId = event.workspaceId;
    emit(const ServiceFeeLoading());
    try {
      final fees = await _serviceFeeRepository.getServiceFees(
        event.workspaceId,
      );
      if (isClosed) return;
      emit(ServiceFeeLoaded(workspaceId: event.workspaceId, fees: fees));
    } on ApiException catch (e) {
      emit(ServiceFeeFailure(e.message));
    } catch (e) {
      emit(ServiceFeeFailure(e.toString()));
    }
  }

  /// Realtime / resync: tải lại ngầm, không hiện loading và không xoá dữ liệu đang xem khi lỗi.
  Future<void> _onRealtimeRequested(
    ServiceFeeRealtimeEvent event,
    Emitter<ServiceFeeState> emit,
  ) async {
    final workspaceId = _workspaceId;
    if (workspaceId == null || state is! ServiceFeeLoaded) return;
    try {
      final fees = await _serviceFeeRepository.getServiceFees(workspaceId);
      if (isClosed) return;
      emit(ServiceFeeLoaded(workspaceId: workspaceId, fees: fees));
    } catch (_) {}
  }

  @override
  Future<void> close() {
    _realtimeSub?.cancel();
    _resyncSub?.cancel();
    return super.close();
  }
}
