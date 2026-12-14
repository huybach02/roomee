import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/widgets/app_bottom_sheet.dart';

Widget _buildTestApp({
  String? title,
  String? subtitle,
  double? heightFactor = 0.6,
  Widget? footer,
}) {
  return MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: () => AppBottomSheet.show<void>(
              context,
              title: title,
              subtitle: subtitle,
              heightFactor: heightFactor,
              builder: (_) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Nội dung sheet'),
                  ),
                  if (footer != null) footer,
                ],
              ),
            ),
            child: const Text('Mở sheet'),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('renders header, body and closes', (tester) async {
    await tester.pumpWidget(
      _buildTestApp(title: 'Tiêu đề sheet', subtitle: 'Mô tả sheet'),
    );

    await tester.tap(find.text('Mở sheet'));
    await tester.pumpAndSettle();

    expect(find.text('Tiêu đề sheet'), findsOneWidget);
    expect(find.text('Mô tả sheet'), findsOneWidget);
    expect(find.text('Nội dung sheet'), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Tiêu đề sheet'), findsNothing);
  });

  testWidgets('without title renders plain sheet without header', (tester) async {
    await tester.pumpWidget(_buildTestApp());

    await tester.tap(find.text('Mở sheet'));
    await tester.pumpAndSettle();

    expect(find.text('Nội dung sheet'), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsNothing);
  });
}
