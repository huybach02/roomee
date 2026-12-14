import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';

class AppBottomSheet {
  AppBottomSheet._();

  static Future<T?> show<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    String? title,
    String? subtitle,
    double? heightFactor,
    bool isScrollControlled = true,
    Color backgroundColor = DefaultColors.white,
    double borderRadius = 20,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: isScrollControlled,
      backgroundColor: backgroundColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(borderRadius)),
      ),
      builder: (sheetContext) {
        final content = builder(sheetContext);

        // Không khung, không cố định chiều cao → trả nguyên nội dung.
        if (title == null && heightFactor == null) {
          return content;
        }

        final column = Column(
          mainAxisSize: heightFactor == null
              ? MainAxisSize.min
              : MainAxisSize.max,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (title != null) ...[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: DefaultColors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontSize: FontSizes.medium,
                              fontWeight: FontWeight.bold,
                              color: DefaultColors.primary,
                            ),
                          ),
                          if (subtitle != null && subtitle!.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              subtitle!,
                              style: const TextStyle(
                                fontSize: FontSizes.small,
                                color: DefaultColors.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(
                        Icons.close_rounded,
                        color: DefaultColors.textSecondary,
                      ),
                      onPressed: () => Navigator.of(sheetContext).pop(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            Flexible(
              fit: heightFactor == null ? FlexFit.loose : FlexFit.tight,
              child: content,
            ),
          ],
        );

        final body = SafeArea(top: false, child: column);

        if (heightFactor == null) return body;

        return SizedBox(
          height: MediaQuery.of(context).size.height * heightFactor,
          child: body,
        );
      },
    );
  }
}
