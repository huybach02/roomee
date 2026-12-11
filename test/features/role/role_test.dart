import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/validation/app_validators.dart';
import 'package:roomee/features/role/data/models/permission_catalog_model.dart';
import 'package:roomee/features/role/data/models/role_model.dart';
import 'package:roomee/features/role/data/role_repository.dart';
import 'package:roomee/features/role/presentation/bloc/permission_catalog_cubit.dart';
import 'package:roomee/features/role/presentation/bloc/role_bloc.dart';
import 'package:roomee/features/role/presentation/screens/role_form_screen.dart';
import 'package:roomee/features/role/presentation/widgets/permission_matrix.dart';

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
    return const PaginationModel(
      data: [],
      total: 0,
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
  ) => throw UnimplementedError();

  @override
  Future<void> deleteRole(String workspaceId, String id) async {}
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
}
