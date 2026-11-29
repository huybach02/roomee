import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';

/// Bộ chọn màu dạng swatch tròn theo bảng màu chuẩn của Design System.
class AppColorPicker extends StatelessWidget {
  static const List<String> defaultPalette = [
    '#092E5D',
    '#ED6B25',
    '#28A745',
    '#17A2B8',
    '#DC3545',
    '#6F42C1',
    '#E83E8C',
    '#FD7E14',
    '#20C997',
    '#0D6EFD',
    '#6610F2',
    '#795548',
    '#009688',
    '#495057',
  ];

  final String? selectedColor;
  final List<String> colors;
  final ValueChanged<String> onChanged;
  final String? labelText;
  final double swatchSize;
  final double spacing;

  const AppColorPicker({
    super.key,
    required this.selectedColor,
    required this.onChanged,
    this.colors = defaultPalette,
    this.labelText,
    this.swatchSize = 32,
    this.spacing = 10,
  });

  /// Chuyển chuỗi HEX (`#RRGGBB`) sang [Color], fallback về [DefaultColors.primary] nếu không hợp lệ.
  static Color parseHex(
    String? hex, {
    Color fallback = DefaultColors.primary,
  }) {
    if (hex == null || hex.trim().isEmpty) return fallback;
    final clean = hex.trim().replaceFirst('#', '');
    if (clean.length != 6) return fallback;
    final value = int.tryParse(clean, radix: 16);
    if (value == null) return fallback;
    return Color(0xFF000000 | value);
  }

  @override
  Widget build(BuildContext context) {
    final normalizedSelected = selectedColor?.trim().toUpperCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (labelText != null) ...[
          Text(
            labelText!,
            style: const TextStyle(
              fontSize: FontSizes.small,
              fontWeight: FontWeight.w600,
              color: DefaultColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
        ],
        Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: colors.map((hex) {
            final swatchColor = parseHex(hex);
            final isSelected = hex.trim().toUpperCase() == normalizedSelected;

            return InkWell(
              borderRadius: BorderRadius.circular(swatchSize),
              onTap: () => onChanged(hex),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                width: swatchSize,
                height: swatchSize,
                decoration: BoxDecoration(
                  color: swatchColor,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected
                        ? DefaultColors.white
                        : Colors.transparent,
                    width: 2,
                  ),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: swatchColor.withValues(alpha: 0.55),
                            blurRadius: 0,
                            spreadRadius: 2,
                          ),
                        ]
                      : null,
                ),
                child: isSelected
                    ? Icon(
                        Icons.check_rounded,
                        size: swatchSize * 0.56,
                        color: DefaultColors.white,
                      )
                    : null,
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
