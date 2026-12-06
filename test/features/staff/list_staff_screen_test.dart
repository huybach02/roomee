import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/widgets/filter/app_filter_drawer.dart';
import 'package:roomee/features/staff/data/staff_repository.dart';
import 'package:roomee/features/staff/presentation/bloc/staff_bloc.dart';
import 'package:roomee/features/staff/presentation/screens/list_staff_screen.dart';
import 'package:roomee/utils/constanst.dart';

class _FakeStaffRepo implements IStaffRepository {
  final List<Map<String, dynamic>?> queryHistory = [];

  @override
  Future<PaginationModel<StaffModel>> getStaffs(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  }) async {
    queryHistory.add(
      queryParameters == null
          ? null
          : Map<String, dynamic>.from(queryParameters),
    );
    return PaginationModel(
      data: [
        StaffModel(
          id: 'staff-1',
          workspaceId: workspaceId,
          userId: 'user-2',
          staffCode: 'KT028-NV01',
          fullName: 'Vũ Văn Long',
          email: 'kt028.vuvanlong@gmail.com',
          phoneNumber: '0910000270',
          joinedAt: DateTime(2026, 12, 6),
          employeeStatus: StaffEmploymentStatus.active,
          isActive: true,
        ),
      ],
      total: 1,
      page: 1,
      limit: 20,
      totalPages: 1,
    );
  }

  @override
  Future<StaffModel> getStaffById(String workspaceId, String id) async {
    throw UnimplementedError();
  }

  @override
  Future<StaffModel> createStaff(
    String workspaceId,
    Map<String, dynamic> data,
  ) async {
    throw UnimplementedError();
  }

  @override
  Future<StaffModel> updateStaff(
    String workspaceId,
    String id,
    Map<String, dynamic> data,
  ) async {
    throw UnimplementedError();
  }

  @override
  Future<void> deleteStaff(String workspaceId, String id) async {}
}

Widget _buildTestApp(IStaffRepository repo) {
  return BlocProvider<StaffBloc>(
    create: (_) => StaffBloc(repository: repo),
    child: MaterialApp(
      locale: const Locale('vi'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('vi'), Locale('en')],
      home: const Scaffold(
        body: ListStaffScreen(workspaceId: 'ws-1', embedded: true),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await AppLocalizations.preload();
  });

  testWidgets(
    'ListStaffScreen opens AppFilterDrawer, applies all filters/sort, and resets',
    (tester) async {
      final repo = _FakeStaffRepo();
      await tester.pumpWidget(_buildTestApp(repo));
      await tester.pumpAndSettle();

      expect(repo.queryHistory, [
        {'sort': 'createdAt:desc', 'page': 1, 'limit': 20},
      ]);

      await tester.tap(find.byTooltip(t('filterTitle')));
      await tester.pumpAndSettle();

      expect(find.text(t('filterTitle')), findsOneWidget);

      Future<void> tapDrawerOption(String label) async {
        final finder = find.descendant(
          of: find.byType(AppFilterDrawer),
          matching: find.text(label),
        );
        await tester.ensureVisible(finder);
        await tester.tap(finder);
        await tester.pump();
      }

      await tapDrawerOption(t('sortJoinedAtDesc'));
      await tapDrawerOption(t('staffStatusProbation'));
      await tapDrawerOption(t('staffAccountLocked'));
      await tapDrawerOption(t('staffPendingPassword'));
      await tapDrawerOption(t('staffLastLoginNever'));
      await tapDrawerOption(t('genderMale'));

      await tester.tap(find.text(t('filterApply')));
      await tester.pumpAndSettle();

      expect(repo.queryHistory.last, {
        'sort': 'joinedAt:desc',
        'employeeStatus': 'probation',
        'isActive': false,
        'isEmailVerified': false,
        'hasLoggedIn': false,
        'gender': 'male',
        'page': 1,
        'limit': 20,
      });
      expect(find.text('6'), findsOneWidget);

      await tester.tap(find.byTooltip(t('filterTitle')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t('filterReset')));
      await tester.pumpAndSettle();

      expect(repo.queryHistory.last, {
        'sort': 'createdAt:desc',
        'page': 1,
        'limit': 20,
      });
      expect(find.text('6'), findsNothing);
    },
  );
}
