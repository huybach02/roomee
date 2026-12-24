import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';

class SystemMessageTile extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;

  const SystemMessageTile({super.key, required this.text, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 8),
        child: Text(
          text,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: FontSizes.small,
            color: DefaultColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
