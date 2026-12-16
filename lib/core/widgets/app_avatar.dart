import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/widgets/app_color_picker.dart';
import 'package:roomee/core/widgets/app_icon_picker.dart';

/// Avatar đa năng dùng chung cho toàn app: hỗ trợ ảnh (`imageProvider` / `imageUrl`),
/// icon từ [AppIconCatalog] hoặc [IconData], chữ cái đầu (`initials`), và tự động fallback.
class AppAvatar extends StatelessWidget {
  final String? imageUrl;
  final ImageProvider? imageProvider;
  final String? iconKey;
  final IconData? icon;
  final IconData fallbackIcon;
  final String? colorHex;
  final Color? color;
  final String? initials;
  final double size;
  final double? iconSize;
  final double borderRadius;
  final bool isCircle;

  const AppAvatar({
    super.key,
    this.imageUrl,
    this.imageProvider,
    this.iconKey,
    this.icon,
    this.fallbackIcon = Icons.apps_rounded,
    this.colorHex,
    this.color,
    this.initials,
    this.size = 40,
    this.iconSize,
    this.borderRadius = 12,
    this.isCircle = false,
  });

  Color get _resolvedColor => color ?? AppColorPicker.parseHex(colorHex);

  Widget _buildFallbackBox(Color resolvedColor) {
    final catalogIcon = AppIconCatalog.findByKey(iconKey);
    final effectiveIcon = catalogIcon ?? icon;
    final trimmedInitials = initials?.trim() ?? '';

    Widget child;
    if (effectiveIcon == null && trimmedInitials.isNotEmpty) {
      final displayText = trimmedInitials.length > 2
          ? trimmedInitials.substring(0, 2).toUpperCase()
          : trimmedInitials.toUpperCase();
      child = Text(
        displayText,
        style: TextStyle(
          fontSize: size * 0.36,
          fontWeight: FontWeight.bold,
          color: resolvedColor,
        ),
      );
    } else {
      child = Icon(
        effectiveIcon ?? fallbackIcon,
        size: iconSize ?? size * 0.6,
        color: resolvedColor,
      );
    }

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: resolvedColor.withValues(alpha: 0.12),
        shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircle ? null : BorderRadius.circular(borderRadius),
        border: Border.all(
          color: resolvedColor.withValues(alpha: 0.2),
          width: 1,
        ),
      ),
      child: child,
    );
  }

  Widget _clipShape(Widget child) {
    if (isCircle) {
      return ClipOval(child: child);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final resolvedColor = _resolvedColor;
    final hasImageUrl = imageUrl != null && imageUrl!.trim().isNotEmpty;

    if (imageProvider != null || hasImageUrl) {
      final imageWidget = imageProvider != null
          ? Image(
              image: imageProvider!,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _buildFallbackBox(resolvedColor),
            )
          : Image.network(
              imageUrl!.trim(),
              width: size,
              height: size,
              fit: BoxFit.cover,
              loadingBuilder: (context, child, loadingProgress) {
                if (loadingProgress == null) return child;
                return _buildFallbackBox(resolvedColor);
              },
              errorBuilder: (_, _, _) => _buildFallbackBox(resolvedColor),
            );

      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: isCircle ? null : BorderRadius.circular(borderRadius),
          border: Border.all(color: DefaultColors.border, width: 1),
        ),
        child: _clipShape(imageWidget),
      );
    }

    return _buildFallbackBox(resolvedColor);
  }
}
