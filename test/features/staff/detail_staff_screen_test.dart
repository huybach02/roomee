import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/features/staff/presentation/screens/detail_staff_screen.dart';
import 'package:roomee/utils/constanst.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await AppLocalizations.preload();
  });

  testWidgets(
    'DetailStaffScreen spaces label and value apart without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final staff = StaffModel(
        id: 'staff-1',
        workspaceId: 'ws-1',
        userId: 'user-2',
        staffCode: 'NV001',
        fullName: 'Nguyễn Văn An',
        email: 'kt1.nguyenvanan@gmail.com',
        phoneNumber: '0901234567',
        joinedAt: DateTime(2026, 12, 5, 15, 37),
        lastLoginAt: DateTime(2026, 12, 5, 15, 37),
        createdAt: DateTime(2026, 12, 6, 15, 37),
        updatedAt: DateTime(2026, 12, 6, 15, 37),
        employeeStatus: StaffEmploymentStatus.active,
        isActive: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('vi'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('vi'), Locale('en')],
          home: DetailStaffScreen(workspaceId: 'ws-1', staff: staff),
        ),
      );
      await tester.pumpAndSettle();

      final labelFinder = find.text(t('fields.accountStatus'));
      final valueFinder = find.text(t('staffAccountActive')).last;
      expect(labelFinder, findsOneWidget);
      expect(valueFinder, findsOneWidget);

      final labelRect = tester.getRect(labelFinder);
      final valueRect = tester.getRect(valueFinder);
      expect(valueRect.left - labelRect.right, greaterThanOrEqualTo(16));
    },
  );
}
