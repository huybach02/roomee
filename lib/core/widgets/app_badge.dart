import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/widgets/app_color_picker.dart';

/// Nhãn badge nhỏ gọn dùng cho mã kí hiệu, trạng thái, tag phân loại...
class AppBadge extends StatelessWidget {
  final String text;
  final String? colorHex;
  final Color? color;
  final double fontSize;
  final bool uppercase;
  final bool showBorder;
  final double borderRadius;
  final EdgeInsetsGeometry padding;

  const AppBadge({
    super.key,
    required this.text,
    this.colorHex,
    this.color,
    this.fontSize = FontSizes.small - 1,
    this.uppercase = false,
    this.showBorder = true,
    this.borderRadius = 6,
    this.padding = const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return const SizedBox.shrink();

    final resolvedColor = color ?? AppColorPicker.parseHex(colorHex);

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: resolvedColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(borderRadius),
        border: showBorder
            ? Border.all(color: resolvedColor.withValues(alpha: 0.28))
            : null,
      ),
      child: Text(
        uppercase ? trimmed.toUpperCase() : trimmed,
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w700,
          letterSpacing: uppercase ? 0.6 : 0,
          color: resolvedColor,
        ),
      ),
    );
  }
}
