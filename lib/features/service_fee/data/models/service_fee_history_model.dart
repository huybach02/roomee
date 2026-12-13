import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

/// 1 dòng lịch sử đổi giá của phí dịch vụ (`GET /service-fees/:id/history`).
class ServiceFeeHistoryModel {
  final String id;
  final int priceBefore;
  final int priceAfter;
  final String? unitBefore;
  final String? unitAfter;
  final ServiceFeeChargeType chargeTypeBefore;
  final ServiceFeeChargeType chargeTypeAfter;
  final String? changedByName;
  final DateTime? createdAt;

  const ServiceFeeHistoryModel({
    required this.id,
    this.priceBefore = 0,
    this.priceAfter = 0,
    this.unitBefore,
    this.unitAfter,
    this.chargeTypeBefore = ServiceFeeChargeType.perRoom,
    this.chargeTypeAfter = ServiceFeeChargeType.perRoom,
    this.changedByName,
    this.createdAt,
  });

  factory ServiceFeeHistoryModel.fromJson(Map<String, dynamic> json) {
    final changedBy = json['changedBy'];

    return ServiceFeeHistoryModel(
      id: json['id']?.toString() ?? '',
      priceBefore: (json['priceBefore'] as num?)?.toInt() ?? 0,
      priceAfter: (json['priceAfter'] as num?)?.toInt() ?? 0,
      unitBefore: json['unitBefore']?.toString(),
      unitAfter: json['unitAfter']?.toString(),
      chargeTypeBefore: ServiceFeeChargeType.fromValue(
        json['chargeTypeBefore']?.toString(),
      ),
      chargeTypeAfter: ServiceFeeChargeType.fromValue(
        json['chargeTypeAfter']?.toString(),
      ),
      changedByName: changedBy is Map
          ? changedBy['fullName']?.toString()
          : null,
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
    );
  }

  /// Chỉ đổi giá: `4.000 đ → 5.000 đ/kWh`.
  /// Đổi kiểu tính/đơn vị: `Theo chỉ số (kWh) 3.500 đ → Theo phòng 100.000 đ`.
  String get priceChangeText {
    final sameType = chargeTypeBefore == chargeTypeAfter;
    final sameUnit = (unitBefore ?? '') == (unitAfter ?? '');

    if (sameType && sameUnit) {
      return '${FunctionHelper.formatCurrency(priceBefore)} → '
          '${FunctionHelper.formatCurrency(priceAfter)}'
          '${_unitSuffix(chargeTypeAfter, unitAfter)}';
    }

    return '${_typeLabel(chargeTypeBefore, unitBefore)} '
        '${FunctionHelper.formatCurrency(priceBefore)} → '
        '${_typeLabel(chargeTypeAfter, unitAfter)} '
        '${FunctionHelper.formatCurrency(priceAfter)}';
  }

  String _typeLabel(ServiceFeeChargeType type, String? unit) {
    final normalizedUnit = unit?.trim();
    final label = t(type.labelKey);
    if (type.requiresUnit &&
        normalizedUnit != null &&
        normalizedUnit.isNotEmpty) {
      return '$label ($normalizedUnit)';
    }
    return label;
  }

  String _unitSuffix(ServiceFeeChargeType type, String? unit) {
    final normalizedUnit = unit?.trim();
    return switch (type) {
      ServiceFeeChargeType.byMeter || ServiceFeeChargeType.byQuantity =>
        normalizedUnit == null || normalizedUnit.isEmpty
            ? ''
            : '/$normalizedUnit',
      ServiceFeeChargeType.perPerson => '/${t('serviceFeePersonUnit')}',
      ServiceFeeChargeType.perRoom => '/${t('serviceFeeRoomUnit')}',
    };
  }
}
