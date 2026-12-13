import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_dropdown_field.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/service_fee/data/models/service_fee_draft.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

/// Card 1 phí dịch vụ: chế độ xem chỉ `enabled: false`, giữ nguyên layout với chế độ sửa.
class ServiceFeeCard extends StatefulWidget {
  final ServiceFeeDraft draft;
  final bool isEditing;

  /// Tăng khi dữ liệu được nạp lại / vào-ra chế độ sửa → card khởi tạo lại controller.
  final int revision;
  final String? errorText;
  final ValueChanged<String>? onNameChanged;
  final ValueChanged<ServiceFeeChargeType>? onChargeTypeChanged;
  final ValueChanged<String>? onUnitChanged;
  final ValueChanged<String>? onPriceChanged;
  final ValueChanged<bool>? onActiveChanged;
  final VoidCallback? onDelete;

  /// Số lần đã đổi giá — chỉ hiện nút Lịch sử khi `> 0` và đang ở chế độ xem.
  final int historyCount;
  final VoidCallback? onHistory;

  const ServiceFeeCard({
    super.key,
    required this.draft,
    this.isEditing = false,
    this.revision = 0,
    this.errorText,
    this.onNameChanged,
    this.onChargeTypeChanged,
    this.onUnitChanged,
    this.onPriceChanged,
    this.onActiveChanged,
    this.onDelete,
    this.historyCount = 0,
    this.onHistory,
  });

  @override
  State<ServiceFeeCard> createState() => _ServiceFeeCardState();
}

class _ServiceFeeCardState extends State<ServiceFeeCard> {
  late final TextEditingController _nameController;
  late final TextEditingController _unitController;
  late final TextEditingController _priceController;

  @override
  void didUpdateWidget(covariant ServiceFeeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision) _syncControllers();
  }

  void _syncControllers() {
    _nameController.text = widget.draft.name;
    _unitController.text = widget.draft.unit;
    _priceController.text = widget.draft.priceText;
  }

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.draft.name);
    _unitController = TextEditingController(text: widget.draft.unit);
    _priceController = TextEditingController(text: widget.draft.priceText);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _unitController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final draft = widget.draft;
    final isEditing = widget.isEditing;
    final requiresUnit = draft.chargeType.requiresUnit;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: DefaultColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: draft.isActive
              ? DefaultColors.border
              : DefaultColors.warning.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: isEditing
                    ? AppTextField(
                        controller: _nameController,
                        labelText: t('fields.serviceFeeName'),
                        hintText: t('fields.serviceFeeNameHint'),
                        dense: true,
                        onChanged: widget.onNameChanged,
                      )
                    : Text(
                        draft.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: FontSizes.standardUp,
                          fontWeight: FontWeight.bold,
                          color: DefaultColors.textPrimary,
                        ),
                      ),
              ),
              if (!isEditing &&
                  widget.historyCount > 0 &&
                  widget.onHistory != null)
                IconButton(
                  tooltip: t('serviceFeeHistoryTitle'),
                  onPressed: widget.onHistory,
                  icon: const Icon(
                    Icons.history_rounded,
                    color: DefaultColors.primary,
                  ),
                ),
              if (isEditing && !draft.isSystem)
                IconButton(
                  tooltip: t('actionDelete'),
                  onPressed: widget.onDelete,
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: DefaultColors.danger,
                  ),
                ),
            ],
          ),
          if (draft.isSystem || !draft.isActive) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (!draft.isActive)
                  AppBadge(
                    text: t('serviceFeeInactiveBadge'),
                    color: DefaultColors.warning,
                    fontSize: FontSizes.small,
                  ),
                if (draft.isSystem)
                  AppBadge(
                    text: t('serviceFeeSystemBadge'),
                    color: DefaultColors.primary,
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          // Chỉ mờ phần nhập liệu; đầu card (tên + badge) giữ rõ để trạng thái "Không áp dụng" nổi bật.
          Opacity(
            opacity: draft.isActive ? 1 : 0.5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppDropdownField<ServiceFeeChargeType>(
                  value: draft.chargeType,
                  enabled: isEditing,
                  labelText: t('fields.serviceFeeChargeType'),
                  options: ServiceFeeChargeType.values
                      .map(
                        (type) => AppDropdownOption(
                          value: type,
                          label: t(type.labelKey),
                        ),
                      )
                      .toList(),
                  onChanged: widget.onChargeTypeChanged,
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
                          enabled: isEditing,
                          onChanged: widget.onUnitChanged,
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: AppTextField(
                        controller: _priceController,
                        labelText: t('fields.serviceFeePrice'),
                        keyboardType: TextInputType.number,
                        enabled: isEditing,
                        inputFormatters: isEditing
                            ? const [ThousandsSeparatorInputFormatter()]
                            : null,
                        onChanged: widget.onPriceChanged,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  t('fields.serviceFeeIsActive'),
                  style: const TextStyle(
                    fontSize: FontSizes.small,
                    color: DefaultColors.textSecondary,
                  ),
                ),
              ),
              Switch.adaptive(
                value: draft.isActive,
                activeThumbColor: DefaultColors.primary,
                onChanged: isEditing ? widget.onActiveChanged : null,
              ),
            ],
          ),
          // Phí không áp dụng thì không hiện đơn giá (tránh hiểu nhầm là 0đ).
          if (draft.isActive)
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: DefaultColors.primary.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  draft.pricePreview,
                  style: const TextStyle(
                    fontSize: FontSizes.standardUp,
                    fontWeight: FontWeight.bold,
                    color: DefaultColors.primary,
                  ),
                ),
              ),
            ),
          if (widget.errorText != null) ...[
            const SizedBox(height: 8),
            Text(
              widget.errorText!,
              style: const TextStyle(
                fontSize: FontSizes.small,
                color: DefaultColors.danger,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
