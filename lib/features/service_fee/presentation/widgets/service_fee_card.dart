import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_dropdown_field.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_model.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

/// Card 1 phí dịch vụ. Phase 1 chỉ đọc (`enabled: false`), Phase 2 bật nhập inline.
class ServiceFeeCard extends StatefulWidget {
  final ServiceFeeModel fee;

  const ServiceFeeCard({super.key, required this.fee});

  @override
  State<ServiceFeeCard> createState() => _ServiceFeeCardState();
}

class _ServiceFeeCardState extends State<ServiceFeeCard> {
  late final TextEditingController _unitController;
  late final TextEditingController _priceController;

  @override
  void initState() {
    super.initState();
    _unitController = TextEditingController();
    _priceController = TextEditingController();
    _syncControllers();
  }

  @override
  void didUpdateWidget(covariant ServiceFeeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.fee.id != widget.fee.id ||
        oldWidget.fee.unit != widget.fee.unit ||
        oldWidget.fee.price != widget.fee.price) {
      _syncControllers();
    }
  }

  void _syncControllers() {
    _unitController.text = widget.fee.unit ?? '';
    _priceController.text = widget.fee.price > 0
        ? FunctionHelper.formatNumber(widget.fee.price)
        : '';
  }

  @override
  void dispose() {
    _unitController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fee = widget.fee;
    final requiresUnit = fee.chargeType.requiresUnit;

    return Opacity(
      opacity: fee.isActive ? 1 : 0.6,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: DefaultColors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: DefaultColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    fee.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: FontSizes.standardUp,
                      fontWeight: FontWeight.bold,
                      color: DefaultColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    if (fee.isSystem)
                      AppBadge(
                        text: t('serviceFeeSystemBadge'),
                        color: DefaultColors.primary,
                      ),
                    if (!fee.isActive)
                      AppBadge(
                        text: t('serviceFeeInactiveBadge'),
                        color: DefaultColors.disabled,
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            AppDropdownField<ServiceFeeChargeType>(
              value: fee.chargeType,
              enabled: false,
              labelText: t('fields.serviceFeeChargeType'),
              options: ServiceFeeChargeType.values
                  .map(
                    (type) => AppDropdownOption(
                      value: type,
                      label: t(type.labelKey),
                    ),
                  )
                  .toList(),
              onChanged: null,
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (requiresUnit) ...[
                  Expanded(
                    child: AppTextField(
                      controller: _unitController,
                      labelText: t('fields.serviceFeeUnit'),
                      hintText: t('fields.serviceFeeUnitHint'),
                      enabled: false,
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: AppTextField(
                    controller: _priceController,
                    labelText: t('fields.serviceFeePrice'),
                    keyboardType: TextInputType.number,
                    enabled: false,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              fee.pricePreview,
              style: const TextStyle(
                fontSize: FontSizes.small,
                fontWeight: FontWeight.w600,
                color: DefaultColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
