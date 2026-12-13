import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/widgets/app_button.dart';

enum AppBannerType { info, warning, danger, success }

class AppBanner extends StatelessWidget {
  final AppBannerType type;
  final String title;
  final String? message;

  /// Có cả [actionText] và [onAction] thì mới hiện nút hành động.
  final String? actionText;
  final VoidCallback? onAction;

  /// Ghi đè icon mặc định của [type].
  final IconData? icon;

  const AppBanner({
    super.key,
    required this.type,
    required this.title,
    this.message,
    this.actionText,
    this.onAction,
    this.icon,
  });

  Color get _color => switch (type) {
    AppBannerType.info => DefaultColors.info,
    AppBannerType.warning => DefaultColors.warning,
    AppBannerType.danger => DefaultColors.danger,
    AppBannerType.success => DefaultColors.success,
  };

  IconData get _icon =>
      icon ??
      switch (type) {
        AppBannerType.info => Icons.info_outline_rounded,
        AppBannerType.warning => Icons.warning_amber_rounded,
        AppBannerType.danger => Icons.error_outline_rounded,
        AppBannerType.success => Icons.check_circle_outline_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final hasMessage = message != null && message!.isNotEmpty;
    final showAction = actionText != null && onAction != null;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(_icon, size: 20, color: _color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: FontSizes.standard,
                    fontWeight: FontWeight.bold,
                    color: DefaultColors.textPrimary,
                  ),
                ),
                if (hasMessage) ...[
                  const SizedBox(height: 2),
                  Text(
                    message!,
                    style: const TextStyle(
                      fontSize: FontSizes.small,
                      color: DefaultColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (showAction) ...[
            const SizedBox(width: 8),
            SizedBox(
              width: 92,
              child: AppButton(
                text: actionText!,
                height: 34,
                fontSize: FontSizes.small,
                onPressed: onAction,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
