import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';

class SystemMessageTile extends StatelessWidget {
  final String text;

  const SystemMessageTile({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 8),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: FontSizes.small,
          color: DefaultColors.textSecondary,
        ),
      ),
    );
  }
}
