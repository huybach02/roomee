import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_history_model.dart';
import 'package:roomee/features/service_fee/data/service_fee_repository.dart';

sealed class ServiceFeeHistoryState {
  const ServiceFeeHistoryState();
}

class ServiceFeeHistoryInitial extends ServiceFeeHistoryState {
  const ServiceFeeHistoryInitial();
}

class ServiceFeeHistoryLoading extends ServiceFeeHistoryState {
  const ServiceFeeHistoryLoading();
}

class ServiceFeeHistoryLoaded extends ServiceFeeHistoryState {
  final List<ServiceFeeHistoryModel> items;

  const ServiceFeeHistoryLoaded(this.items);
}

class ServiceFeeHistoryFailure extends ServiceFeeHistoryState {
  final String message;

  const ServiceFeeHistoryFailure(this.message);
}

/// Lịch sử đổi giá của 1 phí — chỉ đọc, sống trong bottom sheet nên không cần cache.
class ServiceFeeHistoryCubit extends Cubit<ServiceFeeHistoryState> {
  final IServiceFeeRepository _repository;
  final String workspaceId;
  final String serviceFeeId;

  ServiceFeeHistoryCubit({
    required this.workspaceId,
    required this.serviceFeeId,
    IServiceFeeRepository? repository,
  }) : _repository = repository ?? ServiceFeeRepository(),
       super(const ServiceFeeHistoryInitial());

  Future<void> load() async {
    emit(const ServiceFeeHistoryLoading());
    try {
      final items = await _repository.getHistory(workspaceId, serviceFeeId);
      if (!isClosed) emit(ServiceFeeHistoryLoaded(items));
    } on ApiException catch (e) {
      if (!isClosed) emit(ServiceFeeHistoryFailure(e.message));
    } catch (e) {
      if (!isClosed) emit(ServiceFeeHistoryFailure(e.toString()));
    }
  }
}
