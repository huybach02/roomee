import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/widgets/app_banner.dart';

Widget _wrap(Widget child) {
  return MaterialApp(home: Scaffold(body: child));
}

void main() {
  group('AppBanner', () {
    testWidgets('hiển thị tiêu đề, mô tả và nút hành động', (tester) async {
      var tapped = 0;

      await tester.pumpWidget(
        _wrap(
          AppBanner(
            type: AppBannerType.warning,
            title: 'Dữ liệu đã thay đổi',
            message: 'Dữ liệu vừa được thay đổi ở thiết bị khác.',
            actionText: 'Tải lại',
            onAction: () => tapped++,
          ),
        ),
      );

      expect(find.text('Dữ liệu đã thay đổi'), findsOneWidget);
      expect(
        find.text('Dữ liệu vừa được thay đổi ở thiết bị khác.'),
        findsOneWidget,
      );
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);

      await tester.tap(find.text('Tải lại'));
      await tester.pump();
      expect(tapped, 1);
    });

    testWidgets('ẩn nút khi thiếu actionText và ẩn mô tả khi không truyền', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrap(
          const AppBanner(type: AppBannerType.info, title: 'Thông tin'),
        ),
      );

      expect(find.byType(Text), findsOneWidget);
      expect(find.byIcon(Icons.info_outline_rounded), findsOneWidget);
      expect(find.byType(ElevatedButton), findsNothing);
    });

    testWidgets('mỗi loại có màu và icon mặc định riêng', (tester) async {
      for (final entry in {
        AppBannerType.info: (Icons.info_outline_rounded, DefaultColors.info),
        AppBannerType.warning: (
          Icons.warning_amber_rounded,
          DefaultColors.warning,
        ),
        AppBannerType.danger: (
          Icons.error_outline_rounded,
          DefaultColors.danger,
        ),
        AppBannerType.success: (
          Icons.check_circle_outline_rounded,
          DefaultColors.success,
        ),
      }.entries) {
        await tester.pumpWidget(
          _wrap(AppBanner(type: entry.key, title: 'Tiêu đề')),
        );

        final icon = tester.widget<Icon>(find.byType(Icon));
        expect(icon.icon, entry.value.$1, reason: '${entry.key}');
        expect(icon.color, entry.value.$2, reason: '${entry.key}');
      }
    });

    testWidgets('cho phép ghi đè icon', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const AppBanner(
            type: AppBannerType.warning,
            title: 'Cảnh báo',
            icon: Icons.lock_outline_rounded,
          ),
        ),
      );

      expect(find.byIcon(Icons.lock_outline_rounded), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
    });
  });
}
