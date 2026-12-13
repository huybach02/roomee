import 'package:roomee/features/service_fee/data/models/service_fee_model.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

/// Bản nháp của 1 card khi đang ở chế độ chỉnh sửa.
///
/// `id == null` = card tạo mới. `key` định danh card trong UI (`id` hoặc `tempId`).
class ServiceFeeDraft {
  final String? id;
  final String key;
  final String name;
  final ServiceFeeChargeType chargeType;
  final String unit;
  final String priceText;
  final String note;
  final bool isActive;
  final bool isSystem;
  final bool deleted;
  final DateTime? updatedAt;

  const ServiceFeeDraft({
    required this.key,
    this.id,
    this.name = '',
    this.chargeType = ServiceFeeChargeType.perRoom,
    this.unit = '',
    this.priceText = '',
    this.note = '',
    this.isActive = true,
    this.isSystem = false,
    this.deleted = false,
    this.updatedAt,
  });

  factory ServiceFeeDraft.fromModel(ServiceFeeModel fee) {
    return ServiceFeeDraft(
      id: fee.id,
      key: fee.id,
      name: fee.name,
      chargeType: fee.chargeType,
      unit: fee.unit ?? '',
      priceText: fee.price > 0 ? FunctionHelper.formatNumber(fee.price) : '',
      note: fee.note ?? '',
      isActive: fee.isActive,
      isSystem: fee.isSystem,
      updatedAt: fee.updatedAt,
    );
  }

  factory ServiceFeeDraft.empty(String tempId) {
    return ServiceFeeDraft(key: tempId);
  }

  int? get price => FunctionHelper.parseGroupedInt(priceText);

  String get pricePreview => ServiceFeeModel.formatPricePreview(
    chargeType: chargeType,
    unit: chargeType.requiresUnit ? unit.trim() : null,
    price: price ?? 0,
  );

  ServiceFeeDraft copyWith({
    String? name,
    ServiceFeeChargeType? chargeType,
    String? unit,
    String? priceText,
    String? note,
    bool? isActive,
    bool? deleted,
  }) {
    return ServiceFeeDraft(
      id: id,
      key: key,
      name: name ?? this.name,
      chargeType: chargeType ?? this.chargeType,
      unit: unit ?? this.unit,
      priceText: priceText ?? this.priceText,
      note: note ?? this.note,
      isActive: isActive ?? this.isActive,
      isSystem: isSystem,
      deleted: deleted ?? this.deleted,
      updatedAt: updatedAt,
    );
  }

  /// Payload gửi `PUT /service-fees/batch` (mục 5.2).
  Map<String, dynamic> toPayload() {
    if (deleted) {
      return {
        'id': id,
        if (updatedAt != null)
          'updatedAt': updatedAt!.toUtc().toIso8601String(),
        'deleted': true,
      };
    }

    final trimmedNote = note.trim();
    final parsedPrice = price;
    return {
      if (id != null) 'id': id,
      if (updatedAt != null) 'updatedAt': updatedAt!.toUtc().toIso8601String(),
      'name': name.trim(),
      'chargeType': chargeType.value,
      'unit': chargeType.requiresUnit ? unit.trim() : null,
      // Phí “Không áp dụng” có thể bỏ trống đơn giá → giữ nguyên giá cũ trên server.
      if (parsedPrice != null) 'price': parsedPrice,
      'note': trimmedNote.isEmpty ? null : trimmedNote,
      'isActive': isActive,
    };
  }
}
