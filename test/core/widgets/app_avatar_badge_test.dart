import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';

// 1x1 transparent PNG bytes
final _transparentPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

void main() {
  group('AppAvatar', () {
    testWidgets('renders icon from iconKey and colorHex', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppAvatar(
              iconKey: 'star',
              colorHex: '#ED6B25',
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.star_outline_rounded), findsOneWidget);
    });

    testWidgets('falls back to fallbackIcon when iconKey is unknown', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppAvatar(
              iconKey: 'non_existent_key',
              fallbackIcon: Icons.hotel_outlined,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.hotel_outlined), findsOneWidget);
    });

    testWidgets('renders initials when no image or icon is provided', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppAvatar(
              initials: 'hb',
              isCircle: true,
            ),
          ),
        ),
      );

      expect(find.text('HB'), findsOneWidget);
    });

    testWidgets('renders Image when imageProvider is provided', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppAvatar(
              imageProvider: MemoryImage(_transparentPng),
              iconKey: 'star',
              isCircle: true,
            ),
          ),
        ),
      );

      expect(find.byType(Image), findsOneWidget);
      expect(find.byType(ClipOval), findsOneWidget);
      expect(find.byIcon(Icons.star_outline_rounded), findsNothing);
    });
  });

  group('AppBadge', () {
    testWidgets('renders uppercase text when uppercase is true', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppBadge(
              text: 'cg01',
              colorHex: '#092E5D',
              uppercase: true,
            ),
          ),
        ),
      );

      expect(find.text('CG01'), findsOneWidget);
    });

    testWidgets('renders nothing when text is blank', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AppBadge(text: '   '),
          ),
        ),
      );

      expect(find.byType(Text), findsNothing);
    });
  });
}
