import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/features/chat/presentation/widgets/chat_composer.dart';

class _FakeImagePicker extends Fake implements ImagePicker {
  int count = 2;
  final List<int?> limits = [];

  @override
  Future<List<XFile>> pickMultiImage({
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    int? limit,
    bool requestFullMetadata = true,
  }) async {
    limits.add(limit);
    return List.generate(count, (i) => XFile('${limits.length}-$i.jpg'));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(AppLocalizations.preload);
  // Bảng emoji lưu các emoji dùng gần đây qua shared_preferences.
  setUp(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/shared_preferences'),
          (call) async =>
              call.method.startsWith('get') ? <String, Object>{} : true,
        ),
  );

  late List<(String, List<String>)> sent;
  late _FakeImagePicker picker;

  Future<void> pump(WidgetTester tester) async {
    sent = [];
    picker = _FakeImagePicker();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: ChatComposer(
              imagePicker: picker,
              onSend: (content, _, images) =>
                  sent.add((content, images.map((f) => f.path).toList())),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> pick(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.image_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t('imagePickerGallery')));
    await tester.pumpAndSettle();
  }

  final send = find.widgetWithIcon(IconButton, Icons.send_rounded);

  testWidgets('chỉ gửi ảnh, bỏ được từng ảnh', (tester) async {
    await pump(tester);
    expect(tester.widget<IconButton>(send).onPressed, isNull);

    await pick(tester);
    await tester.tap(find.byIcon(Icons.close_rounded).first);
    await tester.pump();
    await tester.tap(send);
    await tester.pump();
    expect(sent.single.$1, '');
    expect(sent.single.$2, ['1-1.jpg']);
    expect(find.byIcon(Icons.close_rounded), findsNothing);
    expect(tester.widget<IconButton>(send).onPressed, isNull);
  });

  testWidgets('gửi ảnh kèm chữ, tối đa 10 ảnh', (tester) async {
    await pump(tester);
    picker.count = 9;
    await pick(tester);
    await pick(tester);
    expect(picker.limits, [10, null]);

    await tester.enterText(find.byType(TextField), 'Phòng đây');
    await tester.pump();
    await tester.tap(send);
    expect(sent.single.$1, 'Phòng đây');
    expect(sent.single.$2, hasLength(10));
  });

  testWidgets('emoji: chèn tại con trỏ, back chỉ đóng bảng', (tester) async {
    await pump(tester);
    await tester.enterText(find.byType(TextField), 'ab');
    tester.widget<TextField>(find.byType(TextField)).controller!.selection =
        const TextSelection.collapsed(offset: 1);

    await tester.tap(find.byIcon(Icons.emoji_emotions_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('😀'));
    await tester.pumpAndSettle();
    expect(find.byType(EmojiPicker), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(EmojiPicker), findsNothing);

    await tester.tap(send);
    expect(sent.single.$1, 'a😀b');
  });
}
