import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/filter/app_filter_drawer.dart';
import 'package:roomee/features/staff/data/staff_repository.dart';
import 'package:roomee/features/staff/presentation/bloc/staff_bloc.dart';
import 'package:roomee/features/staff/presentation/screens/list_staff_screen.dart';
import 'package:roomee/utils/constanst.dart';

class _FakeRealtimeClient implements IRealtimeClient {
  final StreamController<RealtimeEvent> _events =
      StreamController<RealtimeEvent>.broadcast();
  final StreamController<void> _resyncs = StreamController<void>.broadcast();

  @override
  bool get isConnected => true;

  @override
  String? get socketId => 'fake-socket-1';

  @override
  Future<void> connect() async {}

  @override
  void disconnect() {}

  @override
  Stream<RealtimeEvent> on(String entity) =>
      _events.stream.where((e) => e.entity == entity);

  @override
  Stream<void> get onResync => _resyncs.stream;

  void emitEvent(RealtimeEvent event) => _events.add(event);

  @override
  void dispose() {
    _events.close();
    _resyncs.close();
  }
}

class _FakeStaffRepo implements IStaffRepository {
  final List<Map<String, dynamic>?> queryHistory = [];
  List<StaffModel>? items;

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
    final data =
        items ??
        [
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
        ];
    return PaginationModel(
      data: List<StaffModel>.from(data),
      total: data.length,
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

Widget _buildTestApp(IStaffRepository repo, {IRealtimeClient? realtimeClient}) {
  Widget app = BlocProvider<StaffBloc>(
    create: (context) => StaffBloc(
      repository: repo,
      realtimeClient: realtimeClientOf(context),
      coalescerWindow: const Duration(milliseconds: 20),
    ),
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

  if (realtimeClient != null) {
    app = RepositoryProvider<IRealtimeClient>.value(
      value: realtimeClient,
      child: app,
    );
  }

  return app;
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

  testWidgets(
    'ListStaffScreen refreshes list in realtime when staff is created in active workspace',
    (tester) async {
      final realtime = _FakeRealtimeClient();
      addTearDown(realtime.dispose);

      final repo = _FakeStaffRepo()
        ..items = [
          StaffModel(
            id: 'staff-1',
            workspaceId: 'ws-1',
            userId: 'user-2',
            staffCode: 'BMINH-NV01',
            fullName: 'Trần Thị Bình',
            email: 'binh@roomee.vn',
            joinedAt: DateTime(2026, 12, 6),
            employeeStatus: StaffEmploymentStatus.active,
            isActive: true,
          ),
        ];

      await tester.pumpWidget(_buildTestApp(repo, realtimeClient: realtime));
      await tester.pumpAndSettle();

      expect(find.text('Trần Thị Bình'), findsOneWidget);
      expect(find.text('Test user 2'), findsNothing);

      // Sự kiện ở workspace khác -> bỏ qua
      realtime.emitEvent(
        const RealtimeEvent(
          entity: RealtimeEntity.staff,
          action: RealtimeAction.created,
          id: 'staff-other',
          workspaceId: 'ws-other',
        ),
      );
      await tester.pump(const Duration(milliseconds: 60));
      expect(repo.queryHistory.length, 1);

      // Nhân sự mới được tạo ở workspace hiện tại -> tự động đồng bộ
      repo.items = [
        StaffModel(
          id: 'staff-2',
          workspaceId: 'ws-1',
          userId: 'user-3',
          staffCode: 'BMINH-NV03',
          fullName: 'Test user 2',
          email: 'bminh.testuser2@gmail.com',
          joinedAt: DateTime(2026, 12, 11),
          employeeStatus: StaffEmploymentStatus.active,
          isActive: true,
        ),
        ...repo.items!,
      ];

      realtime.emitEvent(
        const RealtimeEvent(
          entity: RealtimeEntity.staff,
          action: RealtimeAction.created,
          id: 'staff-2',
          workspaceId: 'ws-1',
        ),
      );
      await tester.pump(const Duration(milliseconds: 60));
      await tester.pumpAndSettle();

      expect(repo.queryHistory.length, 2);
      expect(find.text('Test user 2'), findsOneWidget);
    },
  );
}
