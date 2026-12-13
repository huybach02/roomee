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

class ServiceFeeFailure extends ServiceFeeState {
  final String message;

  const ServiceFeeFailure(this.message);
}

class ServiceFeeLoaded extends ServiceFeeState {
  final String workspaceId;

  final List<ServiceFeeModel> fees;
  final bool isEditing;
  final List<ServiceFeeDraft> drafts;
  final bool isSaving;
  final bool isDirty;

  final Map<int, String> fieldErrors;

  final bool isStale;

  final bool hasConflict;

  final String? errorMessage;

  final int revision;

  const ServiceFeeLoaded({
    required this.workspaceId,
    required this.fees,
    this.isEditing = false,
    this.drafts = const [],
    this.isSaving = false,
    this.isDirty = false,
    this.fieldErrors = const {},
    this.isStale = false,
    this.hasConflict = false,
    this.errorMessage,
    this.revision = 0,
  });

  ServiceFeeLoaded copyWith({
    List<ServiceFeeModel>? fees,
    bool? isEditing,
    List<ServiceFeeDraft>? drafts,
    bool? isSaving,
    bool? isDirty,
    Map<int, String>? fieldErrors,
    bool? isStale,
    bool? hasConflict,
    String? errorMessage,
    int? revision,
  }) {
    return ServiceFeeLoaded(
      workspaceId: workspaceId,
      fees: fees ?? this.fees,
      isEditing: isEditing ?? this.isEditing,
      drafts: drafts ?? this.drafts,
      isSaving: isSaving ?? this.isSaving,
      isDirty: isDirty ?? this.isDirty,
      fieldErrors: fieldErrors ?? this.fieldErrors,
      isStale: isStale ?? this.isStale,
      hasConflict: hasConflict ?? this.hasConflict,
      errorMessage: errorMessage,
      revision: revision ?? this.revision,
    );
  }
}

/// Lưu batch thành công: dữ liệu mới + cờ để UI hiện thông báo.
class ServiceFeeSaved extends ServiceFeeLoaded {
  const ServiceFeeSaved({
    required super.workspaceId,
    required super.fees,
    super.revision,
  });
}
