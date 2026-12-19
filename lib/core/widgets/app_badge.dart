import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/widgets/app_color_picker.dart';

/// Nhãn badge nhỏ gọn dùng cho mã kí hiệu, trạng thái, tag phân loại...
/// Có thể kèm icon phía trước hoặc nút xoá (dùng cho chip tiện nghi, tag đã chọn...).
class AppBadge extends StatelessWidget {
  final String text;
  final String? colorHex;
  final Color? color;
  final Color? backgroundColor;
  final Color? borderColor;
  final double fontSize;
  final bool uppercase;
  final bool showBorder;
  final double borderRadius;
  final EdgeInsetsGeometry padding;
  final IconData? icon;
  final Color? textColor;
  final VoidCallback? onRemove;

  const AppBadge({
    super.key,
    required this.text,
    this.colorHex,
    this.color,
    this.backgroundColor,
    this.borderColor,
    this.fontSize = FontSizes.small - 1,
    this.uppercase = false,
    this.showBorder = true,
    this.borderRadius = 6,
    this.padding = const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
    this.icon,
    this.textColor,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const SizedBox.shrink();

    final resolvedColor = color ?? AppColorPicker.parseHex(colorHex);

    final label = Text(
      uppercase ? trimmed.toUpperCase() : trimmed,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        letterSpacing: uppercase ? 0.6 : 0,
        color: textColor ?? resolvedColor,
      ),
    );

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? resolvedColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(borderRadius),
        border: showBorder
            ? Border.all(
                color: borderColor ?? resolvedColor.withValues(alpha: 0.28),
              )
            : null,
      ),
      child: icon == null && onRemove == null
          ? label
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: fontSize + 4, color: resolvedColor),
                  const SizedBox(width: 6),
                ],
                Flexible(child: label),
                if (onRemove != null) ...[
                  const SizedBox(width: 2),
                  InkWell(
                    onTap: onRemove,
                    borderRadius: BorderRadius.circular(12),
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: Icon(
                        Icons.close_rounded,
                        size: fontSize + 1,
                        color: resolvedColor.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                ],
              ],
            ),
    );
  }
}
