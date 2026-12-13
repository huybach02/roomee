import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

/// Một dòng phí dịch vụ của workspace (`GET /workspaces/:id/service-fees`).
class ServiceFeeModel {
  final String id;
  final String? code;
  final String name;
  final ServiceFeeChargeType chargeType;
  final String? unit;
  final int price;
  final String? note;
  final bool isSystem;
  final bool isActive;

  /// Số lần đã đổi giá/đơn vị/kiểu tính (0 = chưa từng đổi → ẩn nút Lịch sử).
  final int historyCount;
  final DateTime? createdAt;

  /// Client giữ lại để kiểm tra ghi đè khi lưu batch (Phase 2).
  final DateTime? updatedAt;

  const ServiceFeeModel({
    required this.id,
    required this.name,
    this.code,
    this.chargeType = ServiceFeeChargeType.perRoom,
    this.unit,
    this.price = 0,
    this.note,
    this.isSystem = false,
    this.isActive = true,
    this.historyCount = 0,
    this.createdAt,
    this.updatedAt,
  });

  factory ServiceFeeModel.fromJson(Map<String, dynamic> json) {
    return ServiceFeeModel(
      id: json['id']?.toString() ?? '',
      code: json['code']?.toString(),
      name: json['name']?.toString() ?? '',
      chargeType: ServiceFeeChargeType.fromValue(
        json['chargeType']?.toString(),
      ),
      unit: json['unit']?.toString(),
      price: (json['price'] as num?)?.toInt() ?? 0,
      note: json['note']?.toString(),
      isSystem: json['isSystem'] as bool? ?? false,
      isActive: json['isActive'] as bool? ?? true,
      historyCount: (json['historyCount'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
      updatedAt: DateTime.tryParse(json['updatedAt']?.toString() ?? ''),
    );
  }

  /// `4.000 đ/kWh` · `100.000 đ/phòng/tháng`; chưa nhập giá → "Chưa thiết lập giá".
  String get pricePreview =>
      formatPricePreview(chargeType: chargeType, unit: unit, price: price);

  static String formatPricePreview({
    required ServiceFeeChargeType chargeType,
    required String? unit,
    required int price,
  }) {
    if (price <= 0) return t('serviceFeeNoPrice');

    final amount = FunctionHelper.formatCurrency(price);
    final suffix = switch (chargeType) {
      ServiceFeeChargeType.byMeter || ServiceFeeChargeType.byQuantity => unit,
      ServiceFeeChargeType.perPerson => t('serviceFeePersonUnit'),
      ServiceFeeChargeType.perRoom => t('serviceFeeRoomUnit'),
    };
    return suffix == null || suffix.isEmpty ? amount : '$amount/$suffix';
  }
}
