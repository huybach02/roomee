import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/bloc/active_workspace/active_workspace_cubit.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/permission/permission_cubit.dart';
import 'package:roomee/core/permission/permission_gate.dart';
import 'package:roomee/core/permission/permission_keys.dart';
import 'package:roomee/core/permission/permission_repository.dart';
import 'package:roomee/core/permission/workspace_permission.dart';
import 'package:roomee/core/screens/landlord_screen.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/utils/constanst.dart';

class _FakePermissionRepo implements IPermissionRepository {
  List<WorkspacePermission> result;
  bool fail = false;
  int calls = 0;

  _FakePermissionRepo(this.result);

  @override
  Future<List<WorkspacePermission>> fetchMyPermissions() async {
    calls++;
    if (fail) throw Exception('offline');
    return result;
  }
}

const _wsX = WorkspaceModel(
  id: 'ws-X',
  userId: 'user-Lan',
  name: 'Nhà trọ Hoa Sen',
  code: 'HSEN01',
  area: 100,
  provinceId: 1,
  wardId: 1,
  address: '123 Test',
  contactName: 'Lan',
  contactPhone: '0901234567',
);

PermissionState _stateOf(List<WorkspacePermission> items) =>
    PermissionState.fromList(items);

ActiveWorkspaceCubit _workspaceCubit() => ActiveWorkspaceCubit()
  ..emit(const ActiveWorkspaceState(activeWorkspace: _wsX, workspaces: [_wsX]));

Widget _app({
  required PermissionCubit permissionCubit,
  required Widget child,
  String currentUserId = 'user-An',
}) {
  final authBloc = AuthBloc()
    ..emit(
      Authenticated(
        user: UserModel(
          id: currentUserId,
          email: '$currentUserId@roomee.vn',
          role: currentUserId == 'user-Lan'
              ? UserRole.landlord
              : UserRole.staff,
        ),
        token: 'token',
      ),
    );

  return MultiBlocProvider(
    providers: [
      BlocProvider<AuthBloc>.value(value: authBloc),
      BlocProvider<ActiveWorkspaceCubit>.value(value: _workspaceCubit()),
      BlocProvider<PermissionCubit>.value(value: permissionCubit),
    ],
    child: MaterialApp(
      locale: const Locale('vi'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('vi'), Locale('en')],
      home: child,
    ),
  );
}

void main() {
  setUpAll(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLocalizations.preload();
  });

  group('PermissionState', () {
    final state = _stateOf(const [
      WorkspacePermission(workspaceId: 'ws-X', permissions: {Perm.roomView}),
      WorkspacePermission(workspaceId: 'ws-Y', isOwner: true),
    ]);

    test('can theo danh sách quyền, chủ trọ = toàn quyền', () {
      expect(state.can('ws-X', Perm.roomView), isTrue);
      expect(state.can('ws-X', Perm.roomDelete), isFalse);
      expect(state.can('ws-Y', Perm.staffDelete), isTrue);
      expect(state.can('ws-Z', Perm.roomView), isFalse);
      expect(state.can(null, Perm.roomView), isFalse);
    });

    test('WorkspacePermission parse temporaryUntil', () {
      final wp = WorkspacePermission.fromJson({
        'workspaceId': 'ws-Y',
        'isOwner': false,
        'permissions': ['room.view', 'room.edit'],
        'temporaryUntil': '2026-12-15T16:59:59.000Z',
      });
      expect(wp.permissions, {Perm.roomView, Perm.roomEdit});
      expect(wp.temporaryUntil, DateTime.utc(2026, 12, 15, 16, 59, 59));
    });
  });

  group('PermissionCubit', () {
    test('load: emit quyền đã lưu rồi làm tươi từ server + lưu lại', () async {
      FlutterSecureStorage.setMockInitialValues({
        PermissionCubit.storageKey: jsonEncode([
          {
            'workspaceId': 'ws-X',
            'isOwner': false,
            'permissions': ['room.view'],
            'temporaryUntil': null,
          },
        ]),
      });
      final repo = _FakePermissionRepo(const [
        WorkspacePermission(
          workspaceId: 'ws-X',
          permissions: {Perm.roomView, Perm.roomEdit},
        ),
      ]);
      final cubit = PermissionCubit(repository: repo);
      final emitted = <PermissionState>[];
      final sub = cubit.stream.listen(emitted.add);

      await cubit.load();
      await Future<void>.delayed(Duration.zero);

      expect(emitted.length, 2);
      expect(emitted.first.can('ws-X', Perm.roomEdit), isFalse);
      expect(cubit.state.can('ws-X', Perm.roomEdit), isTrue);

      final saved = await const FlutterSecureStorage().read(
        key: PermissionCubit.storageKey,
      );
      expect(saved, contains('room.edit'));

      await sub.cancel();
      await cubit.close();
    });

    test('refresh lỗi mạng → giữ quyền cũ; clear → xoá hết', () async {
      FlutterSecureStorage.setMockInitialValues({});
      final repo = _FakePermissionRepo(const [
        WorkspacePermission(workspaceId: 'ws-X', permissions: {Perm.roomView}),
      ]);
      final cubit = PermissionCubit(repository: repo);

      await cubit.refresh();
      repo.fail = true;
      await cubit.refresh();
      expect(cubit.state.can('ws-X', Perm.roomView), isTrue);

      await cubit.clear();
      expect(cubit.state.isLoaded, isFalse);
      expect(cubit.state.byWorkspace, isEmpty);
      expect(
        await const FlutterSecureStorage().read(
          key: PermissionCubit.storageKey,
        ),
        isNull,
      );

      await cubit.close();
    });
  });

  group('PermissionGate', () {
    testWidgets('ẩn/hiện theo quyền và tự rebuild khi quyền đổi', (
      tester,
    ) async {
      final cubit = PermissionCubit(
        repository: _FakePermissionRepo(const []),
        initialState: _stateOf(const [
          WorkspacePermission(workspaceId: 'ws-X', permissions: {Perm.roomView}),
        ]),
      );
      addTearDown(cubit.close);

      await tester.pumpWidget(
        _app(
          permissionCubit: cubit,
          child: Scaffold(
            body: Column(
              children: [
                PermissionGate(
                  permission: Perm.roomView,
                  child: const Text('view'),
                ),
                PermissionGate(
                  permission: Perm.roomDelete,
                  fallback: const Text('no-delete'),
                  child: const Text('delete'),
                ),
                const PermissionGate.any(
                  permissions: [Perm.staffEdit, Perm.roomView],
                  child: Text('any'),
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('view'), findsOneWidget);
      expect(find.text('delete'), findsNothing);
      expect(find.text('no-delete'), findsOneWidget);
      expect(find.text('any'), findsOneWidget);

      cubit.emit(
        _stateOf(const [
          WorkspacePermission(
            workspaceId: 'ws-X',
            permissions: {Perm.roomView, Perm.roomDelete},
          ),
        ]),
      );
      await tester.pump();

      expect(find.text('delete'), findsOneWidget);
      expect(find.text('no-delete'), findsNothing);
    });

    testWidgets('thiếu PermissionCubit → hiện fallback', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: PermissionGate(
            permission: Perm.roomView,
            fallback: const Text('fallback'),
            child: const Text('child'),
          ),
        ),
      );
      expect(find.text('child'), findsNothing);
      expect(find.text('fallback'), findsOneWidget);
    });
  });

  group('LandlordScreen – sidebar theo quyền', () {
    Future<void> openSidebar(WidgetTester tester) async {
      await tester.tap(find.text(t('navManageRentals')));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.menu_rounded));
      await tester.pumpAndSettle();
    }

    PermissionCubit cubitWith(List<WorkspacePermission> items) =>
        PermissionCubit(
          repository: _FakePermissionRepo(const []),
          initialState: _stateOf(items),
        );

    testWidgets('nhân sự chỉ có room.view → Thống kê + Phòng', (tester) async {
      final cubit = cubitWith(const [
        WorkspacePermission(workspaceId: 'ws-X', permissions: {Perm.roomView}),
      ]);
      addTearDown(cubit.close);

      await tester.pumpWidget(
        _app(permissionCubit: cubit, child: const LandlordScreen()),
      );
      await tester.pumpAndSettle();
      await openSidebar(tester);

      expect(find.text(t('sidebarRooms')), findsOneWidget);
      expect(find.text(t('sidebarStaff')), findsNothing);
      expect(find.text(t('roles')), findsNothing);
    });

    testWidgets('nhân sự chưa có quyền → chỉ Thống kê + thông báo', (
      tester,
    ) async {
      final cubit = cubitWith(const [WorkspacePermission(workspaceId: 'ws-X')]);
      addTearDown(cubit.close);

      await tester.pumpWidget(
        _app(permissionCubit: cubit, child: const LandlordScreen()),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(t('navManageRentals')));
      await tester.pumpAndSettle();

      expect(find.text(t('noPermissionInWorkspace')), findsOneWidget);

      await tester.tap(find.byIcon(Icons.menu_rounded));
      await tester.pumpAndSettle();
      expect(find.text(t('sidebarRooms')), findsNothing);
      expect(find.text(t('sidebarStaff')), findsNothing);
    });

    testWidgets('chủ trọ thấy đủ mục, kể cả Vai trò', (tester) async {
      final cubit = cubitWith(const [
        WorkspacePermission(workspaceId: 'ws-X', isOwner: true),
      ]);
      addTearDown(cubit.close);

      await tester.pumpWidget(
        _app(
          permissionCubit: cubit,
          currentUserId: 'user-Lan',
          child: const LandlordScreen(),
        ),
      );
      await tester.pumpAndSettle();
      await openSidebar(tester);

      expect(find.text(t('sidebarRooms')), findsOneWidget);
      expect(find.text(t('sidebarStaff')), findsOneWidget);
      expect(find.text(t('roles')), findsOneWidget);
      expect(find.text(t('noPermissionInWorkspace')), findsNothing);
    });
  });
}
