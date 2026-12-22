import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/features/chat/chat_formatter.dart';
import 'package:roomee/features/chat/data/models/chat_message_model.dart';
import 'package:roomee/features/chat/presentation/widgets/chat_composer.dart';
import 'package:roomee/features/chat/presentation/widgets/mention_text_controller.dart';

const _lanId = '11111111-1111-4111-8111-111111111111';
const _hungId = '22222222-2222-4222-8222-222222222222';
const _lan = ChatMentionModel(userId: _lanId, name: 'Lan');
const _hung = ChatMentionModel(userId: _hungId, name: 'Hùng', isOwner: true);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(AppLocalizations.preload);

  group('MentionTextController', () {
    late MentionTextController controller;

    void type(String text, [int? cursor]) =>
        controller.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: cursor ?? text.length),
        );

    setUp(() {
      controller = MentionTextController();
      type('Nhờ @la');
      controller.insertMention(_lan);
    });
    tearDown(() => controller.dispose());

    test('chèn khối rồi gõ tiếp thì token đúng chỗ', () {
      expect(controller.text, 'Nhờ @Lan ');
      type('Nhờ @Lan xem giúp');
      expect(controller.encodedText, 'Nhờ @[$_lanId] xem giúp');
      expect(controller.mentions, [_lan]);
    });

    test('xoá lùi một ký tự là xoá cả khối', () {
      type('Nhờ @Lan');
      expect(controller.mentions, [_lan]);
      type('Nhờ @La');
      expect(controller.text, 'Nhờ ');
      expect(controller.selection.end, 4);
      expect(controller.mentions, isEmpty);
    });

    test('sửa phía trước thì khối dời theo', () {
      type('Anh nhờ @Lan ', 7);
      expect(controller.encodedText, 'Anh nhờ @[$_lanId] ');
      type('@Lan ', 0);
      expect(controller.encodedText, '@[$_lanId] ');
    });

    test('xoá ký tự "@" thừa ngay trước khối không làm mất khối', () {
      type('@Lan ', 0);
      type('@@Lan ', 1);
      type('@Lan ', 0);
      expect(controller.encodedText, '@[$_lanId] ');
    });

    test('chèn chữ vào giữa khối thì thành chữ thường', () {
      type('Nhờ @Lxan ', 7);
      expect(controller.mentions, isEmpty);
      expect(controller.encodedText, 'Nhờ @Lxan ');
    });

    test('hai khối: xoá khối đầu vẫn giữ khối sau', () {
      type('Nhờ @Lan @');
      controller.insertMention(_hung);
      expect(controller.encodedText, 'Nhờ @[$_lanId] @[$_hungId] ');
      type('Nhờ @La @Chủ trọ ', 7);
      expect(controller.encodedText, 'Nhờ  @[$_hungId] ');
    });

    test('chỉ gợi ý khi "@" đứng đầu từ', () {
      type('');
      type('a@b');
      expect(controller.mentionQuery, isNull);
      type('a @b');
      expect(controller.mentionQuery, 'b');
    });
  });

  test('token chỉ được thay khi có trong mentions, luôn theo tên mới nhất', () {
    String render(List<ChatMentionModel> mentions) =>
        ChatFormatter.splitMentions(
          'Nhờ @[$_lanId] và @[$_hungId]',
          mentions,
        ).map((part) => part.text).join();

    expect(render([_lan, _hung]), 'Nhờ @Lan và @${t('chatMentionOwner')}');
    expect(
      render([const ChatMentionModel(userId: _lanId, name: 'Lan Anh')]),
      'Nhờ @Lan Anh và @[$_hungId]',
    );
  });

  testWidgets('gợi ý không dấu, chọn rồi gửi kèm token', (tester) async {
    final sent = <String>[];
    var loads = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChatComposer(
            onSend: (content, mentions) => sent.add(content),
            loadMentionables: () async {
              loads++;
              return [_hung, _lan];
            },
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), '@');
    await tester.pumpAndSettle();
    expect(find.text('Hùng'), findsOneWidget);
    expect(find.text('Lan'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '@chutro');
    await tester.pumpAndSettle();
    expect(find.text('Lan'), findsNothing);
    expect(loads, 1);

    await tester.tap(find.text('Hùng'));
    await tester.pumpAndSettle();
    expect(find.text('Hùng'), findsNothing);

    await tester.tap(find.byIcon(Icons.send_rounded));
    expect(sent, ['@[$_hungId]']);
  });

  testWidgets('người thuê không có gợi ý', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ChatComposer(onSend: (_, _) {})),
      ),
    );
    await tester.enterText(find.byType(TextField), '@');
    await tester.pumpAndSettle();
    expect(find.byType(ListView), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
