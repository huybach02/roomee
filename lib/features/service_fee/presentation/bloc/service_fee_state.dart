part of 'service_fee_bloc.dart';

sealed class ServiceFeeState {
  const ServiceFeeState();
}

class ServiceFeeInitial extends ServiceFeeState {
  const ServiceFeeInitial();
}

class ServiceFeeLoading extends ServiceFeeState {
  const ServiceFeeLoading();
}

class ServiceFeeLoaded extends ServiceFeeState {
  final String workspaceId;
  final List<ServiceFeeModel> fees;

  const ServiceFeeLoaded({required this.workspaceId, required this.fees});
}

class ServiceFeeFailure extends ServiceFeeState {
  final String message;

  const ServiceFeeFailure(this.message);
}
