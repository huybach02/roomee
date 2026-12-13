import 'package:roomee/core/network/network.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_draft.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_history_model.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_model.dart';

class ServiceFeeRemoteDataSource extends BaseService {
  ServiceFeeRemoteDataSource({super.client});

  Future<ApiResponse<List<ServiceFeeModel>>> getServiceFees(
    String workspaceId,
  ) {
    return getDataAll<List<ServiceFeeModel>>(
      '/workspaces/$workspaceId/service-fees',
      fromJsonT: (json) => (json as List<dynamic>)
          .map((e) => ServiceFeeModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<ApiResponse<List<ServiceFeeHistoryModel>>> getHistory(
    String workspaceId,
    String serviceFeeId,
  ) {
    return getDataAll<List<ServiceFeeHistoryModel>>(
      '/workspaces/$workspaceId/service-fees/$serviceFeeId/history',
      fromJsonT: (json) => (json as List<dynamic>)
          .map(
            (e) => ServiceFeeHistoryModel.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
    );
  }

  /// Lưu 1 lần cho cả danh sách (tạo mới + sửa + xoá mềm).
  Future<ApiResponse<List<ServiceFeeModel>>> batchSave(
    String workspaceId,
    List<ServiceFeeDraft> drafts,
  ) {
    return putData<List<ServiceFeeModel>>(
      '/workspaces/$workspaceId/service-fees/batch',
      data: {'fees': drafts.map((draft) => draft.toPayload()).toList()},
      fromJsonT: (json) => (json as List<dynamic>)
          .map((e) => ServiceFeeModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
