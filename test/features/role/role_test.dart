import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/validation/app_validators.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_dropdown_field.dart';
import 'package:roomee/features/role/data/models/permission_catalog_model.dart';
import 'package:roomee/features/role/data/models/role_assignment_model.dart';
import 'package:roomee/features/role/data/models/role_model.dart';
import 'package:roomee/features/role/data/role_repository.dart';
import 'package:roomee/features/role/presentation/bloc/permission_catalog_cubit.dart';
import 'package:roomee/features/role/presentation/bloc/role_bloc.dart';
import 'package:roomee/features/role/presentation/screens/list_role_screen.dart';
import 'package:roomee/features/role/presentation/screens/role_form_screen.dart';
import 'package:roomee/features/role/presentation/widgets/delete_role_dialog.dart';
import 'package:roomee/features/role/presentation/widgets/permission_matrix.dart';
import 'package:roomee/features/role/presentation/widgets/role_card.dart';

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

class _FakeRoleRepo implements IRoleRepository {
  Map<String, dynamic>? createdData;
  final List<Map<String, dynamic>> getRolesQueries = [];
  List<RoleModel> roles = const [];

  /// Lỗi ném ra khi xoá không `force` (giả lập `409 ROLE_IN_USE`).
  ApiException? deleteError;
  final List<bool> deleteForceCalls = [];

  /// Lỗi ném ra khi cập nhật trạng thái không `force` (giả lập `409 ROLE_IN_USE`).
  ApiException? updateError;
  final List<Map<String, dynamic>> updateCalls = [];

  @override
  Future<List<PermissionCatalogModel>> getPermissionCatalog() async => _catalog;

  @override
  Future<RoleModel> createRole(
    String workspaceId,
    Map<String, dynamic> data,
  ) async {
    createdData = data;
    return RoleModel(id: 'role-1', workspaceId: workspaceId, name: 'x');
  }

  @override
  Future<PaginationModel<RoleModel>> getRoles(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  }) async {
    getRolesQueries.add(Map<String, dynamic>.from(queryParameters ?? {}));
    return PaginationModel(
      data: roles,
      total: roles.length,
      page: 1,
      limit: 20,
      totalPages: 1,
    );
  }

  @override
  Future<RoleModel> getRoleById(String workspaceId, String id) =>
      throw UnimplementedError();

  @override
  Future<RoleModel> updateRole(
    String workspaceId,
    String id,
    Map<String, dynamic> data,
  ) async {
    updateCalls.add(Map<String, dynamic>.from(data));
    if (data['force'] != true && updateError != null) {
      throw updateError!;
    }
    final existing = roles.where((r) => r.id == id).firstOrNull;
    return (existing ?? RoleModel(id: id, workspaceId: workspaceId, name: 'x'))
        .copyWith(isActive: data['isActive'] as bool? ?? existing?.isActive);
  }

  @override
  Future<RoleDeleteResultModel> deleteRole(
    String workspaceId,
    String id, {
    bool force = false,
  }) async {
    deleteForceCalls.add(force);
    if (!force && deleteError != null) throw deleteError!;
    return force
        ? const RoleDeleteResultModel(revokedCount: 3, primaryRevokedCount: 2)
        : const RoleDeleteResultModel();
  }
}

Widget _wrap(Widget child) {
  return MaterialApp(
    locale: const Locale('vi'),
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('vi'), Locale('en')],
    home: child,
  );
}

/// Bọc [PermissionMatrix] trong StatefulBuilder để giữ value giữa các lần tick.
Widget _matrixHost(ValueNotifier<RolePermissions> notifier) {
  return _wrap(
    Scaffold(
      body: SingleChildScrollView(
        child: ValueListenableBuilder<RolePermissions>(
          valueListenable: notifier,
          builder: (context, value, _) => PermissionMatrix(
            catalog: _catalog,
            value: value,
            onChanged: (next) => notifier.value = next,
          ),
        ),
      ),
    ),
  );
}

Finder _actionCheckbox(int moduleIndex, String label) {
  final row = find.ancestor(
    of: find.text(label),
    matching: find.byType(InkWell),
  );
  return find.descendant(
    of: row.at(moduleIndex),
    matching: find.byType(Checkbox),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLocalizations.preload();
  });

  group('PermissionMatrix.toggle', () {
    final room = _catalog.first;

    test('tick create/edit/delete tự tick view', () {
      final next = PermissionMatrix.toggle({}, room, 'edit', true);
      expect(next['room'], {'edit': true, 'view': true});
    });

    test('bỏ view thì bỏ toàn bộ action của module', () {
      final value = {
        'room': {'view': true, 'create': true, 'edit': true, 'delete': false},
        'staff': {'view': true},
      };
      final next = PermissionMatrix.toggle(value, room, 'view', false);
      expect(next['room']!.values.every((v) => !v), isTrue);
      expect(next['staff'], {'view': true});
      // Không sửa trực tiếp value đầu vào
      expect(value['room']!['create'], isTrue);
    });

    test('bỏ action khác view thì giữ view', () {
      final value = {
        'room': {'view': true, 'edit': true},
      };
      final next = PermissionMatrix.toggle(value, room, 'edit', false);
      expect(next['room'], {'view': true, 'edit': false});
    });

    test('toggleAll bật / tắt cả module', () {
      final on = PermissionMatrix.toggleAll({}, room, true);
      expect(on['room']!.values.every((v) => v), isTrue);
      final off = PermissionMatrix.toggleAll(on, room, false);
      expect(off['room']!.values.every((v) => !v), isTrue);
    });
  });

  group('PermissionMatrix widget', () {
    testWidgets('hiển thị 2 checkbox trên mỗi hàng', (tester) async {
      final notifier = ValueNotifier<RolePermissions>({});
      await tester.pumpWidget(_matrixHost(notifier));

      final viewPos = tester.getCenter(_actionCheckbox(0, 'Xem'));
      final createPos = tester.getCenter(_actionCheckbox(0, 'Thêm'));
      final editPos = tester.getCenter(_actionCheckbox(0, 'Sửa'));
      final deletePos = tester.getCenter(_actionCheckbox(0, 'Xoá'));

      expect(viewPos.dy, createPos.dy);
      expect(createPos.dx, greaterThan(viewPos.dx));
      expect(editPos.dy, greaterThan(viewPos.dy));
      expect(editPos.dy, deletePos.dy);
      expect(deletePos.dx, greaterThan(editPos.dx));
    });

    testWidgets('không tràn layout trên màn hẹp khi có badge Chỉnh riêng', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        _wrap(
          Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: PermissionMatrix(
                catalog: const [
                  PermissionCatalogModel(
                    module: 'room',
                    label: 'Phòng trọ',
                    actions: [
                      PermissionActionModel(key: 'view', label: 'Xem'),
                      PermissionActionModel(key: 'create', label: 'Thêm'),
                      PermissionActionModel(key: 'delete', label: 'Xoá'),
                    ],
                  ),
                ],
                value: const {
                  'room': {'view': true, 'create': true, 'delete': false},
                },
                customKeys: const {'room.create', 'room.delete'},
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.text(t('customized')), findsNWidgets(2));
    });

    testWidgets('tick Sửa ở Phòng trọ → Xem tự được tick', (tester) async {
      final notifier = ValueNotifier<RolePermissions>({});
      await tester.pumpWidget(_matrixHost(notifier));

      await tester.tap(_actionCheckbox(0, 'Sửa'));
      await tester.pump();

      expect(notifier.value['room'], {'edit': true, 'view': true});
      expect(tester.widget<Checkbox>(_actionCheckbox(0, 'Xem')).value, isTrue);
      expect(tester.widget<Checkbox>(_actionCheckbox(1, 'Xem')).value, isFalse);
    });

    testWidgets('readOnly không có Checkbox, hiện số quyền', (tester) async {
      await tester.pumpWidget(
        _wrap(
          const Scaffold(
            body: SingleChildScrollView(
              child: PermissionMatrix(
                catalog: _catalog,
                value: {
                  'room': {'view': true, 'edit': true},
                },
                readOnly: true,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(Checkbox), findsNothing);
      expect(
        find.text(t('permissionCount', {'granted': '2', 'total': '4'})),
        findsOneWidget,
      );
    });
  });

  group('ListRoleScreen – bộ lọc & sắp xếp', () {
    Widget buildList(_FakeRoleRepo repo) {
      return _wrap(
        BlocProvider(
          create: (_) => RoleBloc(repository: repo),
          child: Scaffold(
            body: ListRoleScreen(workspaceId: 'ws-1', repository: repo),
          ),
        ),
      );
    }

    testWidgets(
      'mở drawer chọn sort + isActive + inUse + modules, áp dụng và reset',
      (tester) async {
        final repo = _FakeRoleRepo();
        await tester.pumpWidget(buildList(repo));
        await tester.pumpAndSettle();

        // Mặc định: sort createdAt:desc, chưa có filter nâng cao
        expect(repo.getRolesQueries.last['sort'], 'createdAt:desc');
        expect(repo.getRolesQueries.last.containsKey('isActive'), isFalse);
        expect(repo.getRolesQueries.last.containsKey('inUse'), isFalse);
        expect(repo.getRolesQueries.last.containsKey('modules'), isFalse);

        // Mở drawer lọc
        await tester.tap(find.byTooltip(t('filterTitle')));
        await tester.pumpAndSettle();

        // Chọn sắp xếp theo số nhân sự, trạng thái Tạm dừng, đang sử dụng, module Phòng trọ
        await tester.tap(find.text(t('sortAssignmentsDesc')));
        await tester.tap(find.text(t('roleStatusInactive')));
        await tester.tap(find.text(t('roleInUse')));
        await tester.tap(find.text('Phòng trọ'));
        await tester.pumpAndSettle();

        await tester.tap(find.text(t('filterApply')));
        await tester.pumpAndSettle();

        expect(repo.getRolesQueries.last['sort'], 'assignmentCount:desc');
        expect(repo.getRolesQueries.last['isActive'], isFalse);
        expect(repo.getRolesQueries.last['inUse'], isTrue);
        expect(repo.getRolesQueries.last['modules'], 'room');
        expect(find.text('4'), findsOneWidget);

        // Mở lại drawer và thiết lập lại
        await tester.tap(find.byTooltip(t('filterTitle')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(t('filterReset')));
        await tester.pumpAndSettle();

        expect(repo.getRolesQueries.last['sort'], 'createdAt:desc');
        expect(repo.getRolesQueries.last.containsKey('isActive'), isFalse);
        expect(repo.getRolesQueries.last.containsKey('inUse'), isFalse);
        expect(repo.getRolesQueries.last.containsKey('modules'), isFalse);
        expect(find.text('4'), findsNothing);
      },
    );

    testWidgets(
      'tắt Switch vai trò chưa gán ai → hiện hộp thoại xác nhận và cập nhật trạng thái',
      (tester) async {
        final repo = _FakeRoleRepo()
          ..roles = const [
            RoleModel(
              id: 'role-1',
              workspaceId: 'ws-1',
              name: 'Thu ngân',
              isActive: true,
              assignmentCount: 0,
            ),
          ];
        await tester.pumpWidget(buildList(repo));
        await tester.pumpAndSettle();

        expect(find.byType(Switch), findsOneWidget);
        expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);

        await tester.tap(find.byType(Switch));
        await tester.pumpAndSettle();

        expect(find.text(t('deactivateRoleConfirmTitle')), findsOneWidget);
        await tester.tap(
          find.widgetWithText(ElevatedButton, t('actionDeactivate')),
        );
        await tester.pumpAndSettle();

        expect(repo.updateCalls, [
          {'isActive': false},
        ]);
        expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
        expect(
          find.descendant(
            of: find.byType(RoleCard),
            matching: find.text(t('roleStatusInactive')),
          ),
          findsOneWidget,
        );
      },
    );
  });

  group('FieldRules.roleName', () {
    test('bắt buộc và tối đa 100 ký tự', () {
      final rule = FieldRules.roleName();
      expect(rule(''), isNotNull);
      expect(rule('   '), isNotNull);
      expect(rule('a' * ValidationConfig.roleNameMax), isNull);
      expect(rule('a' * (ValidationConfig.roleNameMax + 1)), isNotNull);
    });
  });

  group('RoleFormScreen', () {
    // Form nằm trên trang '/' để `context.pop(true)` khi lưu thành công hoạt động.
    Widget buildForm(_FakeRoleRepo repo) {
      final router = GoRouter(
        initialLocation: '/form',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('home')),
            routes: [
              GoRoute(
                path: 'form',
                builder: (_, _) => MultiBlocProvider(
                  providers: [
                    BlocProvider(create: (_) => RoleBloc(repository: repo)),
                    BlocProvider(
                      create: (_) =>
                          PermissionCatalogCubit(repository: repo)..load(),
                    ),
                  ],
                  child: const RoleFormScreen(workspaceId: 'ws-1'),
                ),
              ),
            ],
          ),
        ],
      );
      return MaterialApp.router(
        locale: const Locale('vi'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('vi'), Locale('en')],
        routerConfig: router,
      );
    }

    testWidgets('tên trống → báo lỗi, không gọi API', (tester) async {
      final repo = _FakeRoleRepo();
      await tester.pumpWidget(buildForm(repo));
      await tester.pumpAndSettle();

      final submit = find.text(t('common.createButton'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(find.text(t('validateErrors.fieldRequired')), findsOneWidget);
      expect(repo.createdData, isNull);
    });

    testWidgets('tên > 100 ký tự → báo lỗi', (tester) async {
      final repo = _FakeRoleRepo();
      await tester.pumpWidget(buildForm(repo));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, t('fields.roleName')),
        'a' * (ValidationConfig.roleNameMax + 1),
      );
      final submit = find.text(t('common.createButton'));
      await tester.ensureVisible(submit);
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(
        find.text(
          t('validateErrors.maxLength', {
            'max': '${ValidationConfig.roleNameMax}',
          }),
        ),
        findsOneWidget,
      );
      expect(repo.createdData, isNull);
    });

    testWidgets('hợp lệ → gửi name + permissions đã tick', (tester) async {
      final repo = _FakeRoleRepo();
      await tester.pumpWidget(buildForm(repo));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, t('fields.roleName')),
        '  Quản lý  ',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();
      await tester.ensureVisible(_actionCheckbox(0, 'Sửa'));
      await tester.tap(_actionCheckbox(0, 'Sửa'));
      await tester.pump();

      final submit = find.text(t('common.createButton'));
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();

      expect(repo.createdData?['name'], 'Quản lý');
      expect(repo.createdData?['description'], isNull);
      expect(repo.createdData?['permissions'], {
        'room': {'edit': true, 'view': true},
      });
      // Lưu thành công → quay lại trang trước
      expect(find.text('home'), findsOneWidget);
    });
  });

  group('Xoá vai trò còn người giữ', () {
    const inUseError = ClientException(
      message: 'Vai trò đang được gán cho 2 nhân sự.',
      statusCode: 409,
      errors: {
        'code': 'ROLE_IN_USE',
        'holders': {
          'primary': [
            {'userId': 'u-an', 'fullName': 'Nguyễn Văn An', 'email': 'an@x.vn'},
          ],
          'temporary': [
            {
              'userId': 'u-binh',
              'fullName': 'Trần Thị Bình',
              'email': 'binh@x.vn',
              'homeWorkspace': {'id': 'ws-Y', 'name': 'KTX Bình Minh'},
              'startsAt': '2026-12-09T17:00:00.000Z',
              'expiresAt': '2026-12-15T16:59:59.000Z',
            },
          ],
        },
      },
    );

    test('409 → RoleDeleteInUse kèm holders, rồi trả lại danh sách', () async {
      final repo = _FakeRoleRepo()..deleteError = inUseError;
      final bloc = RoleBloc(repository: repo);
      bloc.add(const RoleLoadEvent(workspaceId: 'ws-X'));
      await bloc.stream.firstWhere((s) => s is RoleLoaded);

      final states = <RoleState>[];
      final sub = bloc.stream.listen(states.add);
      bloc.add(const RoleDeleteEvent(workspaceId: 'ws-X', id: 'role-TN'));
      await bloc.stream.firstWhere((s) => s is RoleLoaded);
      await sub.cancel();

      expect(states[0], isA<RoleLoading>());
      final inUse = states[1] as RoleDeleteInUse;
      expect(inUse.holders.primary.single.displayName, 'Nguyễn Văn An');
      final binh = inUse.holders.temporary.single;
      expect(binh.homeWorkspaceName, 'KTX Bình Minh');
      expect(binh.expiresAt, isNotNull);
      expect(states[2], isA<RoleLoaded>());
      expect(repo.deleteForceCalls, [false]);
      await bloc.close();
    });

    test('force → RoleDeleteSuccess kèm số phân công bị thu hồi', () async {
      final repo = _FakeRoleRepo()..deleteError = inUseError;
      final bloc = RoleBloc(repository: repo);
      bloc.add(
        const RoleDeleteEvent(workspaceId: 'ws-X', id: 'role-TN', force: true),
      );
      final success = await bloc.stream.firstWhere(
        (s) => s is RoleDeleteSuccess,
      ) as RoleDeleteSuccess;

      expect(success.result.revokedCount, 3);
      expect(success.result.primaryRevokedCount, 2);
      expect(repo.deleteForceCalls, [true]);
      await bloc.close();
    });

    testWidgets('Dialog cảnh báo: nhóm chính/tạm, tối đa 5 người, nút Xoá '
        'chỉ bật khi đã tick xác nhận', (tester) async {
      final holders = RoleHoldersModel(
        primary: [
          for (var i = 1; i <= 6; i++)
            RoleHolderBriefModel(userId: 'u$i', fullName: 'NV $i', email: ''),
        ],
        temporary: const [
          RoleHolderBriefModel(
            userId: 'u-binh',
            fullName: 'Trần Thị Bình',
            email: '',
            homeWorkspaceId: 'ws-Y',
            homeWorkspaceName: 'KTX Bình Minh',
          ),
        ],
      );
      bool? result;
      await tester.pumpWidget(
        _wrap(
          Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                result = await showDialog<bool>(
                  context: context,
                  builder: (_) => DeleteRoleDialog(
                    roleName: 'Thu ngân',
                    workspaceId: 'ws-X',
                    holders: holders,
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('• NV 5'), findsOneWidget);
      expect(find.text('• NV 6'), findsNothing);
      expect(find.text(t('andMorePeople', {'count': '1'})), findsOneWidget);
      expect(find.text('• Trần Thị Bình (KTX Bình Minh)'), findsOneWidget);

      ElevatedButton deleteButton() => tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, t('deleteRole')),
      );
      expect(deleteButton().onPressed, isNull);

      await tester.ensureVisible(find.byType(CheckboxListTile));
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      expect(deleteButton().onPressed, isNotNull);

      await tester.tap(find.widgetWithText(ElevatedButton, t('deleteRole')));
      await tester.pumpAndSettle();
      expect(result, isTrue);
    });
  });

  group('Trạng thái vai trò (isActive)', () {
    const inUseError = ClientException(
      message: 'Vai trò đang được gán cho 1 nhân sự.',
      statusCode: 409,
      errors: {
        'code': 'ROLE_IN_USE',
        'holders': {
          'primary': [
            {'userId': 'u-an', 'fullName': 'Nguyễn Văn An', 'email': 'an@x.vn'},
          ],
          'temporary': [],
        },
      },
    );

    test('RoleModel & RoleAssignmentModel parse isActive đúng', () {
      final activeDefault = RoleModel.fromJson({
        'id': 'r1',
        'workspaceId': 'ws1',
        'name': 'Quản lý',
      });
      expect(activeDefault.isActive, isTrue);

      final inactive = RoleModel.fromJson({
        'id': 'r2',
        'workspaceId': 'ws1',
        'name': 'Thu ngân',
        'isActive': false,
      });
      expect(inactive.isActive, isFalse);
      expect(inactive.copyWith(isActive: true).isActive, isTrue);

      final assignment = RoleAssignmentModel.fromJson({
        'id': 'ra1',
        'isPrimary': true,
        'status': 'active',
        'workspace': {'id': 'ws1', 'name': 'WS 1'},
        'role': {'id': 'r2', 'name': 'Thu ngân', 'isActive': false},
      });
      expect(assignment.roleIsActive, isFalse);
    });

    test('409 khi tạm dừng vai trò đang dùng → RoleDeactivateInUse rồi trả lại RoleLoaded', () async {
      final repo = _FakeRoleRepo()
        ..roles = const [
          RoleModel(
            id: 'role-TN',
            workspaceId: 'ws-X',
            name: 'Thu ngân',
            isActive: true,
            assignmentCount: 1,
          ),
        ]
        ..updateError = inUseError;
      final bloc = RoleBloc(repository: repo);
      bloc.add(const RoleLoadEvent(workspaceId: 'ws-X'));
      await bloc.stream.firstWhere((s) => s is RoleLoaded);

      final states = <RoleState>[];
      final sub = bloc.stream.listen(states.add);
      bloc.add(
        const RoleToggleStatusEvent(
          workspaceId: 'ws-X',
          id: 'role-TN',
          isActive: false,
        ),
      );
      await bloc.stream.firstWhere((s) => s is RoleLoaded);
      await sub.cancel();

      expect(states[0], isA<RoleDeactivateInUse>());
      final inUse = states[0] as RoleDeactivateInUse;
      expect(inUse.holders.primary.single.displayName, 'Nguyễn Văn An');
      expect(states[1], isA<RoleLoaded>());
      expect(repo.updateCalls, [
        {'isActive': false},
      ]);
      await bloc.close();
    });

    test(
      'force: true → RoleToggleStatusSuccess và cập nhật isActive tại chỗ',
      () async {
        final repo = _FakeRoleRepo()
          ..roles = const [
            RoleModel(
              id: 'role-TN',
              workspaceId: 'ws-X',
              name: 'Thu ngân',
              isActive: true,
              assignmentCount: 1,
            ),
          ]
          ..updateError = inUseError;
        final bloc = RoleBloc(repository: repo);
        bloc.add(const RoleLoadEvent(workspaceId: 'ws-X'));
        await bloc.stream.firstWhere((s) => s is RoleLoaded);

        final states = <RoleState>[];
        final sub = bloc.stream.listen(states.add);
        bloc.add(
          const RoleToggleStatusEvent(
            workspaceId: 'ws-X',
            id: 'role-TN',
            isActive: false,
            force: true,
          ),
        );
        final updated =
            await bloc.stream.firstWhere((s) => s is RoleLoaded) as RoleLoaded;
        await sub.cancel();

        expect(states[0], isA<RoleToggleStatusSuccess>());
        expect(updated.roles.single.isActive, isFalse);
        expect(repo.updateCalls, [
          {'isActive': false, 'force': true},
        ]);
        await bloc.close();
      },
    );

    testWidgets(
      'Dialog cảnh báo tạm dừng: nút Tạm dừng chỉ bật sau khi tick xác nhận',
      (tester) async {
        const holders = RoleHoldersModel(
          primary: [
            RoleHolderBriefModel(
              userId: 'u-an',
              fullName: 'Nguyễn Văn An',
              email: 'an@x.vn',
            ),
          ],
        );
        bool? result;
        await tester.pumpWidget(
          _wrap(
            Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showDialog<bool>(
                    context: context,
                    builder: (_) => const DeleteRoleDialog(
                      roleName: 'Thu ngân',
                      workspaceId: 'ws-X',
                      holders: holders,
                      isDeactivate: true,
                    ),
                  );
                },
                child: const Text('open'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('open'));
        await tester.pumpAndSettle();

        expect(
          find.text(t('deactivateRoleInUseTitle', {'name': 'Thu ngân'})),
          findsOneWidget,
        );
        expect(find.text('• Nguyễn Văn An'), findsOneWidget);

        ElevatedButton confirmBtn() => tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, t('actionDeactivate')),
        );
        expect(confirmBtn().onPressed, isNull);

        await tester.ensureVisible(find.byType(CheckboxListTile));
        await tester.tap(find.byType(CheckboxListTile));
        await tester.pump();
        expect(confirmBtn().onPressed, isNotNull);

        await tester.tap(
          find.widgetWithText(ElevatedButton, t('actionDeactivate')),
        );
        await tester.pumpAndSettle();
        expect(result, isTrue);
      },
    );

    testWidgets(
      'AppDropdownField hiển thị đủ vai trò nhưng disable vai trò tạm dừng và hiện badge bên phải',
      (tester) async {
        String? selected;
        await tester.pumpWidget(
          _wrap(
            Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => AppDropdownField<String>(
                  value: selected,
                  labelText: t('primaryRole'),
                  options: [
                    const AppDropdownOption(value: 'r1', label: 'Quản lý'),
                    AppDropdownOption(
                      value: 'r2',
                      label: 'Thu ngân',
                      enabled: false,
                      trailing: AppBadge(
                        text: t('roleStatusInactive'),
                        color: DefaultColors.textSecondary,
                      ),
                    ),
                  ],
                  onChanged: (val) => setState(() => selected = val),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byType(TextFormField));
        await tester.pumpAndSettle();

        expect(find.text('Quản lý'), findsOneWidget);
        expect(find.text('Thu ngân'), findsOneWidget);
        expect(find.text(t('roleStatusInactive')), findsOneWidget);

        // Chạm vai trò bị tạm dừng → không chọn, sheet vẫn mở
        await tester.tap(find.text('Thu ngân'));
        await tester.pumpAndSettle();
        expect(selected, isNull);
        expect(find.text('Quản lý'), findsOneWidget);

        // Chạm vai trò đang hoạt động → chọn thành công
        await tester.tap(find.text('Quản lý'));
        await tester.pumpAndSettle();
        expect(selected, 'r1');
      },
    );
  });
}
