import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/validation/app_validators.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_draft.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_model.dart';
import 'package:roomee/features/service_fee/data/service_fee_repository.dart';
import 'package:roomee/utils/constanst.dart';

part 'service_fee_event.dart';
part 'service_fee_state.dart';

class ServiceFeeBloc extends Bloc<ServiceFeeEvent, ServiceFeeState> {
  final IServiceFeeRepository _serviceFeeRepository;
  StreamSubscription<RealtimeEvent>? _realtimeSub;
  StreamSubscription<void>? _resyncSub;
  String? _workspaceId;
  int _revision = 0;
  int _tempSeq = 0;

  ServiceFeeBloc({
    IServiceFeeRepository? repository,
    IRealtimeClient? realtimeClient,
  }) : _serviceFeeRepository = repository ?? ServiceFeeRepository(),
       super(const ServiceFeeInitial()) {
    on<ServiceFeeLoadEvent>(_onLoadRequested);
    on<ServiceFeeReloadEvent>(_onReloadRequested);
    on<ServiceFeeRealtimeEvent>(_onRealtimeRequested);
    on<ServiceFeeEnterEditEvent>(_onEnterEditRequested);
    on<ServiceFeeCancelEditEvent>(_onCancelEditRequested);
    on<ServiceFeeAddCardEvent>(_onAddCardRequested);
    on<ServiceFeeRemoveCardEvent>(_onRemoveCardRequested);
    on<ServiceFeeDraftChangedEvent>(_onDraftChanged);
    on<ServiceFeeConfirmEvent>(_onConfirmRequested);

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
    await _fetch(event.workspaceId, emit, silent: false);
  }

  Future<void> _onReloadRequested(
    ServiceFeeReloadEvent event,
    Emitter<ServiceFeeState> emit,
  ) async {
    final current = state;
    if (current is! ServiceFeeLoaded) return;

    emit(
      current.copyWith(
        isEditing: false,
        drafts: const [],
        isSaving: false,
        isDirty: false,
        fieldErrors: const {},
        isStale: false,
        hasConflict: false,
        revision: ++_revision,
      ),
    );
    await _fetch(current.workspaceId, emit, silent: true);
  }

  /// Đang sửa ⇒ chỉ bật banner cảnh báo; đang xem ⇒ tải lại ngầm.
  void _onRealtimeRequested(
    ServiceFeeRealtimeEvent event,
    Emitter<ServiceFeeState> emit,
  ) {
    final current = state;
    if (current is! ServiceFeeLoaded) return;

    if (current.isEditing) {
      if (!current.isStale) emit(current.copyWith(isStale: true));
      return;
    }
    _fetch(current.workspaceId, emit, silent: true);
  }

  void _onEnterEditRequested(
    ServiceFeeEnterEditEvent event,
    Emitter<ServiceFeeState> emit,
  ) {
    final current = state;
    if (current is! ServiceFeeLoaded || current.isEditing) return;

    emit(
      current.copyWith(
        isEditing: true,
        drafts: current.fees
            .map(ServiceFeeDraft.fromModel)
            .toList(growable: false),
        isDirty: false,
        fieldErrors: const {},
        isStale: false,
        hasConflict: false,
        revision: ++_revision,
      ),
    );
  }

  void _onCancelEditRequested(
    ServiceFeeCancelEditEvent event,
    Emitter<ServiceFeeState> emit,
  ) {
    final current = state;
    if (current is! ServiceFeeLoaded || !current.isEditing) return;

    emit(
      current.copyWith(
        isEditing: false,
        drafts: const [],
        isDirty: false,
        fieldErrors: const {},
        revision: ++_revision,
      ),
    );
  }

  void _onAddCardRequested(
    ServiceFeeAddCardEvent event,
    Emitter<ServiceFeeState> emit,
  ) {
    final current = state;
    if (current is! ServiceFeeLoaded || !current.isEditing) return;
    if (current.drafts.length >= maxServiceFeesPerWorkspace) return;

    emit(
      current.copyWith(
        drafts: [...current.drafts, ServiceFeeDraft.empty('new-${++_tempSeq}')],
        isDirty: true,
      ),
    );
  }

  void _onRemoveCardRequested(
    ServiceFeeRemoveCardEvent event,
    Emitter<ServiceFeeState> emit,
  ) {
    final current = state;
    if (current is! ServiceFeeLoaded || !current.isEditing) return;

    final index = current.drafts.indexWhere((draft) => draft.key == event.key);
    if (index < 0 || current.drafts[index].isSystem) return;

    final drafts = List<ServiceFeeDraft>.from(current.drafts);
    if (drafts[index].id == null) {
      drafts.removeAt(index);
    } else {
      // Phí đã lưu: giữ lại trong danh sách và đánh dấu xoá để gửi lên server.
      drafts[index] = drafts[index].copyWith(deleted: true);
    }

    emit(current.copyWith(drafts: drafts, isDirty: true));
  }

  void _onDraftChanged(
    ServiceFeeDraftChangedEvent event,
    Emitter<ServiceFeeState> emit,
  ) {
    final current = state;
    if (current is! ServiceFeeLoaded || !current.isEditing) return;

    final index = current.drafts.indexWhere((draft) => draft.key == event.key);
    if (index < 0) return;

    final drafts = List<ServiceFeeDraft>.from(current.drafts);
    drafts[index] = drafts[index].copyWith(
      name: event.name,
      chargeType: event.chargeType,
      unit: event.unit,
      priceText: event.priceText,
      note: event.note,
      isActive: event.isActive,
    );

    final fieldErrors = Map<int, String>.from(current.fieldErrors)
      ..remove(index);

    emit(
      current.copyWith(drafts: drafts, fieldErrors: fieldErrors, isDirty: true),
    );
  }

  Future<void> _onConfirmRequested(
    ServiceFeeConfirmEvent event,
    Emitter<ServiceFeeState> emit,
  ) async {
    final current = state;
    if (current is! ServiceFeeLoaded ||
        !current.isEditing ||
        current.isSaving) {
      return;
    }

    final errors = _validate(current.drafts);
    if (errors.isNotEmpty) {
      emit(current.copyWith(fieldErrors: errors, hasConflict: false));
      return;
    }

    emit(
      current.copyWith(
        isSaving: true,
        fieldErrors: const {},
        hasConflict: false,
      ),
    );

    try {
      final fees = await _serviceFeeRepository.batchSave(
        current.workspaceId,
        current.drafts,
      );
      if (isClosed) return;
      emit(
        ServiceFeeSaved(
          workspaceId: current.workspaceId,
          fees: fees,
          revision: ++_revision,
        ),
      );
    } on ClientException catch (e) {
      if (isClosed) return;
      if (e.statusCode == 409) {
        emit(current.copyWith(isSaving: false, hasConflict: true));
        return;
      }
      emit(
        current.copyWith(
          isSaving: false,
          fieldErrors: _mapServerErrors(e.errors),
          errorMessage: e.message,
        ),
      );
    } on ApiException catch (e) {
      if (isClosed) return;
      emit(current.copyWith(isSaving: false, errorMessage: e.message));
    } catch (e) {
      if (isClosed) return;
      emit(current.copyWith(isSaving: false, errorMessage: e.toString()));
    }
  }

  Future<void> _fetch(
    String workspaceId,
    Emitter<ServiceFeeState> emit, {
    required bool silent,
  }) async {
    try {
      final fees = await _serviceFeeRepository.getServiceFees(workspaceId);
      if (isClosed) return;
      emit(
        ServiceFeeLoaded(
          workspaceId: workspaceId,
          fees: fees,
          revision: ++_revision,
        ),
      );
    } on ApiException catch (e) {
      if (!silent && !isClosed) emit(ServiceFeeFailure(e.message));
    } catch (e) {
      if (!silent && !isClosed) emit(ServiceFeeFailure(e.toString()));
    }
  }

  /// Validate toàn bộ danh sách trước khi gửi (mục 4.1). Trả `index → message`.
  Map<int, String> _validate(List<ServiceFeeDraft> drafts) {
    final errors = <int, String>{};
    final names = <String>{};

    for (var index = 0; index < drafts.length; index++) {
      final draft = drafts[index];
      if (draft.deleted) continue;

      final nameError = FieldRules.serviceFeeName()(draft.name);
      if (nameError != null) {
        errors[index] = nameError;
      } else {
        final name = draft.name.trim();
        if (!names.add(name)) {
          errors[index] = t('validateErrors.serviceFeeNameExists');
        }
      }

      if (draft.chargeType.requiresUnit) {
        final unitError = FieldRules.serviceFeeUnit(required: draft.isActive)(
          draft.unit,
        );
        if (unitError != null) errors.putIfAbsent(index, () => unitError);
      }

      // Phí “Không áp dụng” không bắt buộc đơn giá (khớp validate của backend).
      if (draft.isActive) {
        final priceError = FieldRules.serviceFeePrice()(draft.priceText);
        if (priceError != null) errors.putIfAbsent(index, () => priceError);
      }
    }

    return errors;
  }

  /// Map `errors` của server về `index` card. Hỗ trợ cả `{index, field}` của service
  /// và `{field: "fees.1.unit"}` do middleware validate sinh ra.
  Map<int, String> _mapServerErrors(dynamic errors) {
    final result = <int, String>{};
    if (errors is! List) return result;

    for (final raw in errors) {
      if (raw is! Map) continue;
      final message = raw['message'];
      if (message is! String) continue;

      final index = raw['index'];
      if (index is int) {
        result.putIfAbsent(index, () => message);
        continue;
      }

      final field = raw['field'];
      if (field is String) {
        final match = RegExp(r'^fees\.(\d+)\.').firstMatch(field);
        if (match != null) {
          result.putIfAbsent(int.parse(match.group(1)!), () => message);
        }
      }
    }

    return result;
  }

  @override
  Future<void> close() {
    _realtimeSub?.cancel();
    _resyncSub?.cancel();
    return super.close();
  }
}
