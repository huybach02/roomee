// ignore_for_file: invalid_use_of_visible_for_testing_member, invalid_use_of_protected_member

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/bloc/active_workspace/active_workspace_cubit.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/widgets/app_dropdown_field.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/role/data/models/permission_catalog_model.dart';
import 'package:roomee/features/role/data/models/role_assignment_model.dart';
import 'package:roomee/features/role/data/models/role_model.dart';
import 'package:roomee/features/role/data/role_assignment_repository.dart';
import 'package:roomee/features/role/data/role_repository.dart';
import 'package:roomee/features/role/presentation/bloc/permission_catalog_cubit.dart';
import 'package:roomee/features/role/presentation/bloc/staff_role_bloc.dart';
import 'package:roomee/features/role/presentation/screens/assignment_permission_screen.dart';
import 'package:roomee/features/role/presentation/widgets/assign_role_sheet.dart';
import 'package:roomee/features/role/presentation/widgets/permission_matrix.dart';
import 'package:roomee/features/staff/data/staff_repository.dart';
import 'package:roomee/features/staff/presentation/bloc/staff_bloc.dart';
import 'package:roomee/features/staff/presentation/screens/detail_staff_screen.dart';
import 'package:roomee/features/staff/presentation/screens/staff_form_screen.dart';
import 'package:roomee/utils/constanst.dart';

const _actions = [
  PermissionActionModel(key: 'view', label: 'Xem'),
  PermissionActionModel(key: 'create', label: 'Thêm'),
  PermissionActionModel(key: 'edit', label: 'Sửa'),
  PermissionActionModel(key: 'delete', label: 'Xoá'),
];

const _catalog = [
  PermissionCatalogModel(module: 'room', label: 'Phòng trọ', actions: _actions),
  PermissionCatalogModel(module: 'staff', label: 'Nhân sự', actions: _actions),
];

Map<String, dynamic> _state(bool allowed, [bool custom = false]) => {
  'allowed': allowed,
  'custom': custom,
};

/// `as-1` ở mục 5.3 của plan (An bị thu hồi riêng `room.delete`).
final _primaryJson = <String, dynamic>{
  'id': 'as-1',
  'isPrimary': true,
  'status': 'active',
  'role': {
    'id': 'role-QL',
    'name': 'Quản lý',
    'permissions': {
      'room': {'view': true, 'create': true, 'edit': true, 'delete': true},
      'staff': {'view': true, 'create': true, 'edit': true, 'delete': false},
    },
  },
  'workspace': {'id': 'ws-X', 'name': 'Nhà trọ Hoa Sen', 'code': 'HSEN01'},
  'startsAt': '2026-10-31T17:00:00.000Z',
  'expiresAt': null,
  'note': null,
  'permissions': {
    'room': {
      'view': _state(true),
      'create': _state(true),
      'edit': _state(true),
      'delete': _state(false, true),
    },
    'staff': {
      'view': _state(true),
      'create': _state(true),
      'edit': _state(true),
      'delete': _state(false),
    },
  },
};

class _FakeRealtimeClient implements IRealtimeClient {
  final _events = StreamController<RealtimeEvent>.broadcast();
  final _resyncs = StreamController<void>.broadcast();

  @override
  bool get isConnected => true;

  @override
  String? get socketId => null;

  @override
  Future<void> connect() async {}

  @override
  void disconnect() {}

  @override
  Stream<RealtimeEvent> on(String entity) =>
      _events.stream.where((e) => e.entity == entity);

  @override
  Stream<void> get onResync => _resyncs.stream;

  void emit(String entity) => _events.add(
    RealtimeEvent(entity: entity, action: RealtimeAction.updated),
  );

  void emitResync() => _resyncs.add(null);

  @override
  void dispose() {
    _events.close();
    _resyncs.close();
  }
}

class _FakeRoleAssignmentRepo implements IRoleAssignmentRepository {
  StaffRoleAssignmentsModel data;
  RolePermissions? updatedPermissions;
  String? resetWorkspaceId;
  String? resetId;

  _FakeRoleAssignmentRepo(this.data);

  @override
  Future<RoleAssignmentModel> updatePermissions(
    String workspaceId,
    String id,
    RolePermissions permissions,
  ) async {
    updatedPermissions = permissions;
    return RoleAssignmentModel.fromJson(_primaryJson);
  }

  @override
  Future<RoleAssignmentModel> resetToRole(String workspaceId, String id) async {
    resetWorkspaceId = workspaceId;
    resetId = id;
    data = const StaffRoleAssignmentsModel();
    return RoleAssignmentModel.fromJson(_primaryJson);
  }

  String? revokedWorkspaceId;
  String? revokedId;
  Map<String, dynamic>? assignedData;
  Map<String, dynamic>? periodData;

  @override
  Future<void> revoke(String workspaceId, String id) async {
    revokedWorkspaceId = workspaceId;
    revokedId = id;
    data = StaffRoleAssignmentsModel(
      effective: data.effective,
      assignments: data.assignments.where((a) => a.id != id).toList(),
    );
  }

  @override
  Future<RoleAssignmentModel> assignTemporary(
    String workspaceId, {
    required String userId,
    required String roleId,
    required DateTime startsAt,
    required DateTime expiresAt,
    String? note,
  }) async {
    assignedData = {
      'workspaceId': workspaceId,
      'userId': userId,
      'roleId': roleId,
      'startsAt': startsAt,
      'expiresAt': expiresAt,
      'note': note,
    };
    return RoleAssignmentModel.fromJson(_primaryJson);
  }

  @override
  Future<RoleAssignmentModel> updatePeriod(
    String workspaceId,
    String id, {
    DateTime? startsAt,
    required DateTime expiresAt,
    String? note,
  }) async {
    periodData = {
      'workspaceId': workspaceId,
      'id': id,
      'startsAt': startsAt,
      'expiresAt': expiresAt,
      'note': note,
    };
    return RoleAssignmentModel.fromJson(_primaryJson);
  }

  @override
  Future<StaffRoleAssignmentsModel> getStaffRoleAssignments(
    String workspaceId,
    String staffId,
  ) async {
    loadCalls++;
    return data;
  }

  int loadCalls = 0;

  @override
  Future<List<RoleAssignmentModel>> getRoleHolders(
    String workspaceId,
    String roleId,
  ) async => const [];
}

class _FakeRoleRepo implements IRoleRepository {
  final List<RoleModel> roles;

  _FakeRoleRepo({
    this.roles = const [
      RoleModel(id: 'role-QL', workspaceId: 'ws-X', name: 'Quản lý'),
    ],
  });

  @override
  Future<List<PermissionCatalogModel>> getPermissionCatalog() async => _catalog;

  @override
  Future<PaginationModel<RoleModel>> getRoles(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  }) async => PaginationModel(
    data: roles,
    total: roles.length,
    page: 1,
    limit: roles.length,
    totalPages: 1,
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeStaffRepo implements IStaffRepository {
  Map<String, dynamic>? createdData;

  @override
  Future<StaffModel> createStaff(
    String workspaceId,
    Map<String, dynamic> data,
  ) async {
    createdData = data;
    return _staff;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

final _staff = StaffModel(
  id: 'staff-An',
  workspaceId: 'ws-X',
  userId: 'user-An',
  fullName: 'Nguyễn Văn An',
  email: 'an@roomee.vn',
  staffCode: 'HSEN01-NV01',
  joinedAt: DateTime(2026, 11, 1),
  createdAt: DateTime(2026, 11, 1),
  updatedAt: DateTime(2026, 11, 1),
);

const _workspace = WorkspaceModel(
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

List<BlocProvider> _authProviders(String currentUserId) {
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
  final workspaceCubit = ActiveWorkspaceCubit()
    ..emit(
      const ActiveWorkspaceState(
        activeWorkspace: _workspace,
        workspaces: [_workspace],
      ),
    );

  return [
    BlocProvider<AuthBloc>.value(value: authBloc),
    BlocProvider<ActiveWorkspaceCubit>.value(value: workspaceCubit),
  ];
}

/// Màn hình test nằm trên 1 route con để `context.pop()` hoạt động.
Widget _wrap(List<BlocProvider> providers, Widget screen) {
  final router = GoRouter(
    initialLocation: '/screen',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => const Scaffold(body: Text('home')),
        routes: [GoRoute(path: 'screen', builder: (_, _) => screen)],
      ),
    ],
  );

  return MultiBlocProvider(
    providers: providers,
    child: MaterialApp.router(
      locale: const Locale('vi'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('vi'), Locale('en')],
      routerConfig: router,
    ),
  );
}

Widget _buildApp({
  required String currentUserId,
  required StaffRoleAssignmentsModel data,
  _FakeRoleAssignmentRepo? repository,
}) {
  return _wrap([
    ..._authProviders(currentUserId),
    BlocProvider<StaffRoleBloc>(
      create: (_) => StaffRoleBloc(
        repository: repository ?? _FakeRoleAssignmentRepo(data),
      ),
    ),
    BlocProvider<PermissionCatalogCubit>(
      create: (_) =>
          PermissionCatalogCubit(repository: _FakeRoleRepo())..load(),
    ),
  ], DetailStaffScreen(workspaceId: 'ws-X', staff: _staff));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLocalizations.preload();
  });

  group('RoleAssignmentModel', () {
    test('selection lấy allowed, customKeys lấy các action custom', () {
      final model = RoleAssignmentModel.fromJson(_primaryJson);

      expect(model.isPrimary, isTrue);
      expect(model.roleName, 'Quản lý');
      expect(model.workspace.id, 'ws-X');
      expect(model.rolePermissions['room']?['delete'], isTrue);
      expect(model.selection['room'], {
        'view': true,
        'create': true,
        'edit': true,
        'delete': false,
      });
      expect(model.customKeys, {'room.delete'});
    });

    test('StaffRoleAssignmentsModel.primary trả về vai trò chính', () {
      final data = StaffRoleAssignmentsModel.fromJson({
        'effective': [
          {
            'workspace': _primaryJson['workspace'],
            'permissions': ['room.view'],
          },
        ],
        'assignments': [_primaryJson],
      });

      expect(data.effective.single.permissions, ['room.view']);
      expect(data.primary?.id, 'as-1');
      expect(const StaffRoleAssignmentsModel().primary, isNull);
    });
  });

  group('DetailStaffScreen – tab Vai trò & quyền', () {
    testWidgets('người không phải chủ trọ không thấy tab', (tester) async {
      await tester.pumpWidget(
        _buildApp(
          currentUserId: 'user-Other',
          data: const StaffRoleAssignmentsModel(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TabBar), findsNothing);
      expect(find.text(t('rolesAndPermissions')), findsNothing);
      expect(find.text(t('basicInfo')), findsOneWidget);
    });

    testWidgets('chủ trọ thấy quyền thực tế + card vai trò chính', (
      tester,
    ) async {
      final data = StaffRoleAssignmentsModel.fromJson({
        'effective': [
          {
            'workspace': _primaryJson['workspace'],
            'permissions': [
              'room.view',
              'room.create',
              'room.edit',
              'staff.view',
              'staff.create',
              'staff.edit',
            ],
          },
        ],
        'assignments': [_primaryJson],
      });

      await tester.pumpWidget(_buildApp(currentUserId: 'user-Lan', data: data));
      await tester.pumpAndSettle();

      expect(find.byType(TabBar), findsOneWidget);
      await tester.tap(find.text(t('rolesAndPermissions')));
      await tester.pumpAndSettle();

      expect(find.text(t('effectivePermissions')), findsOneWidget);
      expect(find.text('Quản lý'), findsOneWidget);
      expect(find.text(t('primary')), findsOneWidget);
      expect(find.textContaining('6/8'), findsOneWidget);
      expect(find.text(t('assignPrimaryRole')), findsNothing);
    });

    testWidgets('chưa có vai trò chính → trạng thái rỗng + nút gán', (
      tester,
    ) async {
      await tester.pumpWidget(
        _buildApp(
          currentUserId: 'user-Lan',
          data: const StaffRoleAssignmentsModel(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text(t('rolesAndPermissions')));
      await tester.pumpAndSettle();

      expect(find.text(t('noPermissions')), findsOneWidget);
      expect(find.text(t('noPrimaryRole')), findsOneWidget);
      expect(find.text(t('assignPrimaryRole')), findsOneWidget);
    });
  });

  group('StaffFormScreen – vai trò chính', () {
    Widget buildForm(List<BlocProvider> providers, _FakeStaffRepo staffRepo) {
      return _wrap([
        ...providers,
        BlocProvider<StaffBloc>(
          create: (_) => StaffBloc(repository: staffRepo),
        ),
      ], StaffFormScreen(workspaceId: 'ws-X', roleRepository: _FakeRoleRepo()));
    }

    testWidgets('không phải chủ trọ → không có ô Vai trò chính', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildForm(_authProviders('user-Other'), _FakeStaffRepo()),
      );
      await tester.pumpAndSettle();

      expect(find.text(t('primaryRole')), findsNothing);
    });

    testWidgets('chủ trọ chọn vai trò → gửi roleId khi tạo', (tester) async {
      final staffRepo = _FakeStaffRepo();
      await tester.pumpWidget(buildForm(_authProviders('user-Lan'), staffRepo));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, t('fields.fullName')),
        'Nguyễn Văn An',
      );

      final roleField = find.widgetWithText(TextFormField, t('primaryRole'));
      await tester.ensureVisible(roleField);
      await tester.tap(roleField);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Quản lý').last);
      await tester.pumpAndSettle();

      final submit = find.text(t('common.createButton'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(staffRepo.createdData?['roleId'], 'role-QL');
    });
  });

  group('Chỉnh quyền riêng (Phase 4)', () {
    // Màn hình cao để mọi nút nằm trong viewport, không cần cuộn.
    void useTallView(WidgetTester tester) {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    final primaryData = StaffRoleAssignmentsModel.fromJson({
      'effective': const [],
      'assignments': [_primaryJson],
    });

    testWidgets('card: badge "N riêng", nút Chỉnh quyền riêng + Khôi phục', (
      tester,
    ) async {
      useTallView(tester);
      final repo = _FakeRoleAssignmentRepo(primaryData);
      await tester.pumpWidget(
        _buildApp(
          currentUserId: 'user-Lan',
          data: primaryData,
          repository: repo,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(t('rolesAndPermissions')));
      await tester.pumpAndSettle();

      expect(find.text(t('customCount', {'count': '1'})), findsOneWidget);

      await tester.tap(find.text('Quản lý'));
      await tester.pumpAndSettle();
      // Bảng quyền chỉ xem: room.delete gắn badge "Chỉnh riêng".
      expect(find.text(t('customized')), findsOneWidget);
      expect(find.byType(Checkbox), findsNothing);

      final reset = find.text(t('resetToRole'));
      expect(find.text(t('customizePermissions')), findsOneWidget);
      await tester.tap(reset);
      await tester.pumpAndSettle();
      // Dialog xác nhận → đồng ý.
      await tester.tap(find.text(t('confirm')));
      await tester.pumpAndSettle();

      expect(repo.resetWorkspaceId, 'ws-X');
      expect(repo.resetId, 'as-1');
      expect(find.text(t('noPrimaryRole')), findsOneWidget);
    });

    testWidgets('card không có chỉnh riêng → ẩn nút Khôi phục', (tester) async {
      useTallView(tester);
      final json = Map<String, dynamic>.from(_primaryJson);
      final perms = Map<String, dynamic>.from(json['permissions'] as Map);
      perms['room'] = {
        ...perms['room'] as Map<String, dynamic>,
        'delete': _state(true),
      };
      json['permissions'] = perms;
      final data = StaffRoleAssignmentsModel.fromJson({
        'effective': const [],
        'assignments': [json],
      });

      await tester.pumpWidget(_buildApp(currentUserId: 'user-Lan', data: data));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t('rolesAndPermissions')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Quản lý'));
      await tester.pumpAndSettle();

      expect(find.text(t('customCount', {'count': '1'})), findsNothing);
      expect(find.text(t('customized')), findsNothing);
      expect(find.text(t('customizePermissions')), findsOneWidget);
      expect(find.text(t('resetToRole')), findsNothing);
    });

    Widget buildScreen(_FakeRoleAssignmentRepo repo) {
      return _wrap(
        _authProviders('user-Lan'),
        AssignmentPermissionScreen(
          assignment: RoleAssignmentModel.fromJson(_primaryJson),
          catalog: _catalog,
          repository: repo,
        ),
      );
    }

    Finder actionCheckbox(int moduleIndex, String label) => find
        .descendant(
          of: find.byType(PermissionMatrix),
          matching: find.widgetWithText(InkWell, label),
        )
        .at(moduleIndex);

    testWidgets('badge Riêng tính lại ngay khi tick, Lưu gửi dạng boolean', (
      tester,
    ) async {
      useTallView(tester);
      final repo = _FakeRoleAssignmentRepo(primaryData);
      await tester.pumpWidget(buildScreen(repo));
      await tester.pumpAndSettle();

      expect(find.text(t('customized')), findsOneWidget); // room.delete

      // Tick staff.delete (khác vai trò) → thêm 1 badge.
      await tester.tap(actionCheckbox(1, 'Xoá'));
      await tester.pumpAndSettle();
      expect(find.text(t('customized')), findsNWidgets(2));

      // Tick lại room.delete (trùng vai trò) → hết riêng.
      await tester.tap(actionCheckbox(0, 'Xoá'));
      await tester.pumpAndSettle();
      expect(find.text(t('customized')), findsOneWidget);

      final save = find.text(t('common.saveChanges'));
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pumpAndSettle();

      expect(repo.updatedPermissions?['room']?['delete'], isTrue);
      expect(repo.updatedPermissions?['staff']?['delete'], isTrue);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('rời màn khi chưa lưu → dialog bỏ thay đổi', (tester) async {
      useTallView(tester);
      await tester.pumpWidget(
        buildScreen(_FakeRoleAssignmentRepo(primaryData)),
      );
      await tester.pumpAndSettle();

      await tester.tap(actionCheckbox(1, 'Xoá'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
      await tester.pumpAndSettle();

      expect(find.text(t('discardChangesConfirm')), findsOneWidget);
      await tester.tap(find.text(t('discard')));
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('chưa đổi gì → back không hỏi', (tester) async {
      useTallView(tester);
      await tester.pumpWidget(
        buildScreen(_FakeRoleAssignmentRepo(primaryData)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.arrow_back_ios_new));
      await tester.pumpAndSettle();

      expect(find.text(t('discardChangesConfirm')), findsNothing);
      expect(find.text('home'), findsOneWidget);
    });
  });

  group('Vai trò tạm (Phase 5)', () {
    void useTallView(WidgetTester tester) {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    DateTime dateOnly(DateTime value) =>
        DateTime(value.year, value.month, value.day);

    /// `as-3` ở mục 5.3: An giữ tạm Thu ngân của Y.
    Map<String, dynamic> temporaryJson({
      String status = 'active',
      required DateTime startsAt,
      required DateTime expiresAt,
    }) => {
      'id': 'as-3',
      'isPrimary': false,
      'status': status,
      'role': {
        'id': 'role-TN',
        'name': 'Thu ngân',
        'permissions': {
          'room': {'view': true, 'edit': true},
        },
      },
      'workspace': {'id': 'ws-Y', 'name': 'KTX Bình Minh', 'code': 'BMIN01'},
      'startsAt': startsAt.toUtc().toIso8601String(),
      'expiresAt': expiresAt.toUtc().toIso8601String(),
      'note': 'Thay Bình nghỉ phép',
      'permissions': {
        'room': {
          'view': _state(true),
          'create': _state(false),
          'edit': _state(true),
          'delete': _state(false),
        },
      },
    };

    testWidgets('tab: card tạm (badge thời hạn + workspace khác), badge Tạm, '
        'thu hồi', (tester) async {
      useTallView(tester);
      final expiresAt = DateTime(2026, 12, 15, 23, 59, 59);
      final data = StaffRoleAssignmentsModel.fromJson({
        'effective': [
          {
            'workspace': _primaryJson['workspace'],
            'permissions': ['room.view'],
          },
          {
            'workspace': {
              'id': 'ws-Y',
              'name': 'KTX Bình Minh',
              'code': 'BMIN01',
            },
            'permissions': ['room.view', 'room.edit'],
          },
        ],
        'assignments': [
          _primaryJson,
          temporaryJson(startsAt: DateTime(2026, 12, 10), expiresAt: expiresAt),
        ],
      });
      final repo = _FakeRoleAssignmentRepo(data);
      await tester.pumpWidget(
        _buildApp(currentUserId: 'user-Lan', data: data, repository: repo),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(t('rolesAndPermissions')));
      await tester.pumpAndSettle();

      expect(find.text(t('temporaryUntil', {'date': '15/12'})), findsOneWidget);
      // Badge workspace khác (khối Quyền thực tế đang thu gọn vì có 2 workspace).
      expect(find.text('KTX Bình Minh'), findsOneWidget);

      await tester.tap(find.text(t('effectivePermissions')));
      await tester.pumpAndSettle();
      expect(find.text(t('temporary')), findsOneWidget);

      await tester.tap(find.text('Thu ngân'));
      await tester.pumpAndSettle();
      expect(find.text(t('editPeriod')), findsOneWidget);

      await tester.tap(find.text(t('revokeRole')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          t('revokeRoleConfirm', {'role': 'Thu ngân', 'name': 'Nguyễn Văn An'}),
        ),
        findsOneWidget,
      );
      await tester.tap(find.text(t('revoke')));
      await tester.pumpAndSettle();

      expect(repo.revokedWorkspaceId, 'ws-Y');
      expect(repo.revokedId, 'as-3');
      expect(find.text('Thu ngân'), findsNothing);
      expect(find.text(t('noTemporaryRoles')), findsOneWidget);
    });

    testWidgets('vai trò tạm chưa hiệu lực → "Từ dd/MM đến dd/MM"', (
      tester,
    ) async {
      useTallView(tester);
      final data = StaffRoleAssignmentsModel.fromJson({
        'effective': const [],
        'assignments': [
          temporaryJson(
            status: 'upcoming',
            startsAt: DateTime(2026, 12, 20),
            expiresAt: DateTime(2026, 12, 31, 23, 59, 59),
          ),
        ],
      });
      await tester.pumpWidget(_buildApp(currentUserId: 'user-Lan', data: data));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t('rolesAndPermissions')));
      await tester.pumpAndSettle();

      expect(
        find.text(t('startsFromTo', {'from': '20/12', 'to': '31/12'})),
        findsOneWidget,
      );
      expect(find.text(t('noPrimaryRole')), findsOneWidget);
    });

    Widget buildSheet(
      _FakeRoleAssignmentRepo repo, {
      RoleAssignmentModel? assignment,
    }) {
      return _wrap(
        _authProviders('user-Lan'),
        Scaffold(
          body: AssignRoleSheet(
            userId: 'user-An',
            staffName: 'Nguyễn Văn An',
            workspaces: const [
              WorkspaceBriefModel(
                id: 'ws-X',
                name: 'Nhà trọ Hoa Sen',
                code: 'HSEN01',
              ),
            ],
            initialWorkspaceId: 'ws-X',
            heldRoleIds: const {'role-QL'},
            catalog: _catalog,
            assignment: assignment,
            repository: repo,
            roleRepository: _FakeRoleRepo(
              roles: const [
                RoleModel(id: 'role-QL', workspaceId: 'ws-X', name: 'Quản lý'),
                RoleModel(
                  id: 'role-NS',
                  workspaceId: 'ws-X',
                  name: 'Phụ trách nhân sự',
                  permissions: {
                    'staff': {'view': true, 'create': true},
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    testWidgets('gán tạm: bắt buộc vai trò + đến ngày, ẩn vai trò đang giữ', (
      tester,
    ) async {
      useTallView(tester);
      final repo = _FakeRoleAssignmentRepo(const StaffRoleAssignmentsModel());
      await tester.pumpWidget(buildSheet(repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text(t('assignRole')));
      await tester.pumpAndSettle();
      // Vai trò + Đến ngày.
      expect(find.text(t('validateErrors.fieldRequired')), findsNWidgets(2));
      expect(repo.assignedData, isNull);

      await tester.tap(
        find.widgetWithText(AppDropdownField<String>, t('fields.role')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Quản lý'), findsNothing);
      await tester.tap(find.text('Phụ trách nhân sự'));
      await tester.pumpAndSettle();

      expect(find.textContaining(t('viewRolePermissions')), findsOneWidget);
      expect(find.text(t('validateErrors.fieldRequired')), findsOneWidget);
    });

    testWidgets('sửa thời hạn: Đến ngày trước Từ ngày → lỗi, không gọi API', (
      tester,
    ) async {
      useTallView(tester);
      final now = DateTime.now();
      final repo = _FakeRoleAssignmentRepo(const StaffRoleAssignmentsModel());
      final assignment = RoleAssignmentModel.fromJson(
        temporaryJson(
          status: 'upcoming',
          startsAt: dateOnly(now.add(const Duration(days: 10))),
          expiresAt: dateOnly(now.add(const Duration(days: 5))),
        ),
      );
      await tester.pumpWidget(buildSheet(repo, assignment: assignment));
      await tester.pumpAndSettle();

      await tester.tap(find.text(t('common.saveChanges')));
      await tester.pumpAndSettle();

      expect(find.text(t('validateErrors.invalidPeriod')), findsOneWidget);
      expect(repo.periodData, isNull);
    });

    testWidgets('sửa thời hạn vai trò đã hiệu lực: không gửi Từ ngày, '
        'Đến ngày = 23:59:59', (tester) async {
      useTallView(tester);
      final now = DateTime.now();
      final end = dateOnly(now.add(const Duration(days: 5)));
      final repo = _FakeRoleAssignmentRepo(const StaffRoleAssignmentsModel());
      final assignment = RoleAssignmentModel.fromJson(
        temporaryJson(
          startsAt: dateOnly(now.subtract(const Duration(days: 1))),
          expiresAt: DateTime(end.year, end.month, end.day, 23, 59, 59),
        ),
      );
      await tester.pumpWidget(buildSheet(repo, assignment: assignment));
      await tester.pumpAndSettle();

      await tester.tap(find.text(t('common.saveChanges')));
      await tester.pumpAndSettle();

      expect(repo.periodData?['workspaceId'], 'ws-Y');
      expect(repo.periodData?['id'], 'as-3');
      expect(repo.periodData?['startsAt'], isNull);
      expect(
        repo.periodData?['expiresAt'],
        DateTime(end.year, end.month, end.day, 23, 59, 59),
      );
      expect(repo.periodData?['note'], 'Thay Bình nghỉ phép');
      expect(find.text('home'), findsOneWidget);
    });
  });

  group('Realtime (Phase 7)', () {
    test(
      'StaffRoleBloc tải lại khi có role / permission / resync; chưa mở tab → bỏ qua',
      () async {
        Future<void> settle() =>
            Future<void>.delayed(const Duration(milliseconds: 50));
        final rt = _FakeRealtimeClient();
        final repo = _FakeRoleAssignmentRepo(const StaffRoleAssignmentsModel());
        final bloc = StaffRoleBloc(
          repository: repo,
          realtimeClient: rt,
          coalescerWindow: const Duration(milliseconds: 10),
        );

        rt.emit(RealtimeEntity.role);
        await settle();
        expect(repo.loadCalls, 0);

        bloc.add(
          const StaffRoleLoadEvent(workspaceId: 'ws-X', staffId: 'staff-An'),
        );
        await settle();
        expect(repo.loadCalls, 1);
        expect(bloc.state, isA<StaffRoleLoaded>());

        // Vai trò tạm hết hạn (job): role + permission liền nhau → gộp 1 lần tải.
        rt.emit(RealtimeEntity.role);
        rt.emit(RealtimeEntity.permission);
        await settle();
        expect(repo.loadCalls, 2);

        rt.emitResync();
        await settle();
        expect(repo.loadCalls, 3);

        // Sự kiện không liên quan → không tải.
        rt.emit(RealtimeEntity.room);
        await settle();
        expect(repo.loadCalls, 3);

        await bloc.close();
        rt.dispose();
      },
    );
  });
}
