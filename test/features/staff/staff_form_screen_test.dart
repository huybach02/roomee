import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/bloc/active_workspace/active_workspace_cubit.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/features/staff/data/staff_repository.dart';
import 'package:roomee/features/staff/presentation/bloc/staff_bloc.dart';
import 'package:roomee/features/staff/presentation/screens/staff_form_screen.dart';
import 'package:roomee/features/workspace/data/workspace_repository.dart';
import 'package:roomee/utils/constanst.dart';

class _FakeStaffRepo implements IStaffRepository {
  @override
  Future<PaginationModel<StaffModel>> getStaffs(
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

class _FakeWorkspaceRepo implements IWorkspaceRepository {
  final List<WorkspaceModel> workspaces;

  _FakeWorkspaceRepo(this.workspaces);

  @override
  Future<PaginationModel<WorkspaceModel>> getWorkspaces({
    Map<String, dynamic>? queryParameters,
  }) async {
    return PaginationModel(
      data: workspaces,
      total: workspaces.length,
      page: 1,
      limit: workspaces.length,
      totalPages: 1,
    );
  }

  @override
  Future<WorkspaceModel> getWorkspaceById(String id) async {
    return workspaces.firstWhere((w) => w.id == id);
  }

  @override
  Future<WorkspaceModel> createWorkspace(Map<String, dynamic> data) async {
    throw UnimplementedError();
  }

  @override
  Future<WorkspaceModel> updateWorkspace(
    String id,
    Map<String, dynamic> data,
  ) async {
    throw UnimplementedError();
  }

  @override
  Future<void> deleteWorkspace(String id) async {}
}

WorkspaceModel _makeWorkspace({
  required String id,
  required String code,
  String name = 'Khu trọ test',
}) {
  return WorkspaceModel(
    id: id,
    userId: 'user-1',
    name: name,
    code: code,
    area: 100,
    provinceId: 1,
    wardId: 1,
    address: '123 Test',
    contactName: 'Tester',
    contactPhone: '0901234567',
  );
}

Widget _buildTestApp({
  required String workspaceId,
  ActiveWorkspaceCubit? activeWorkspaceCubit,
  StaffModel? staff,
}) {
  return MultiBlocProvider(
    providers: [
      BlocProvider<StaffBloc>(
        create: (_) => StaffBloc(repository: _FakeStaffRepo()),
      ),
      if (activeWorkspaceCubit != null)
        BlocProvider<ActiveWorkspaceCubit>.value(value: activeWorkspaceCubit),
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
      home: StaffFormScreen(workspaceId: workspaceId, staff: staff),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLocalizations.preload();
  });

  group('ActiveWorkspaceState.findById', () {
    test('returns matching activeWorkspace, workspace in list, or null', () {
      final ws1 = _makeWorkspace(id: 'ws-1', code: 'KT1');
      final ws2 = _makeWorkspace(id: 'ws-2', code: 'WS2');
      final state = ActiveWorkspaceState(
        activeWorkspace: ws1,
        workspaces: [ws1, ws2],
      );

      expect(state.findById('ws-1')?.code, 'KT1');
      expect(state.findById('ws-2')?.code, 'WS2');
      expect(state.findById('missing'), isNull);
    });
  });

  group('StaffFormScreen email suggestion', () {
    testWidgets(
      'suggests email using workspace code resolved by workspaceId from ActiveWorkspaceCubit',
      (tester) async {
        final ws1 = _makeWorkspace(id: 'ws-1', code: 'KT1');
        final ws2 = _makeWorkspace(id: 'ws-2', code: 'WS2');
        final cubit = ActiveWorkspaceCubit(
          repository: _FakeWorkspaceRepo([ws1, ws2]),
          storage: const FlutterSecureStorage(),
        );
        addTearDown(cubit.close);
        await cubit.loadWorkspaces();

        await tester.pumpWidget(
          _buildTestApp(workspaceId: 'ws-2', activeWorkspaceCubit: cubit),
        );
        await tester.pumpAndSettle();

        final fullNameField = find.widgetWithText(
          TextFormField,
          t('fields.fullName'),
        );
        final emailField = find.widgetWithText(
          TextFormField,
          t('fields.email'),
        );

        await tester.enterText(fullNameField, 'Nguyễn Văn An');
        await tester.pump();

        final emailWidget = tester.widget<TextFormField>(emailField);
        expect(emailWidget.controller?.text, 'ws2.nguyenvanan@gmail.com');

        // Sửa tay email thì không bị ghi đè khi đổi họ tên
        await tester.enterText(emailField, 'custom@roomee.vn');
        await tester.enterText(fullNameField, 'Trần Thị Bình');
        await tester.pump();
        expect(emailWidget.controller?.text, 'custom@roomee.vn');
      },
    );

    testWidgets(
      'falls back to localName@gmail.com when ActiveWorkspaceCubit is not provided',
      (tester) async {
        await tester.pumpWidget(_buildTestApp(workspaceId: 'ws-1'));
        await tester.pumpAndSettle();

        final fullNameField = find.widgetWithText(
          TextFormField,
          t('fields.fullName'),
        );
        final emailField = find.widgetWithText(
          TextFormField,
          t('fields.email'),
        );

        await tester.enterText(fullNameField, 'Lê Minh Tuấn');
        await tester.pump();

        final emailWidget = tester.widget<TextFormField>(emailField);
        expect(emailWidget.controller?.text, 'leminhtuan@gmail.com');
      },
    );

    testWidgets('does not overwrite email in edit mode', (tester) async {
      final ws1 = _makeWorkspace(id: 'ws-1', code: 'KT1');
      final cubit = ActiveWorkspaceCubit(
        repository: _FakeWorkspaceRepo([ws1]),
        storage: const FlutterSecureStorage(),
      );
      addTearDown(cubit.close);
      await cubit.loadWorkspaces();

      final staff = StaffModel(
        id: 'staff-1',
        workspaceId: 'ws-1',
        userId: 'user-2',
        staffCode: 'NV001',
        fullName: 'Nguyễn Văn An',
        email: 'existing@roomee.vn',
        joinedAt: DateTime(2026, 1, 1),
        employeeStatus: StaffEmploymentStatus.active,
        isActive: true,
      );

      await tester.pumpWidget(
        _buildTestApp(
          workspaceId: 'ws-1',
          activeWorkspaceCubit: cubit,
          staff: staff,
        ),
      );
      await tester.pumpAndSettle();

      final fullNameField = find.widgetWithText(
        TextFormField,
        t('fields.fullName'),
      );
      final emailField = find.widgetWithText(TextFormField, t('fields.email'));

      await tester.enterText(fullNameField, 'Tên Đã Đổi');
      await tester.pump();

      final emailWidget = tester.widget<TextFormField>(emailField);
      expect(emailWidget.enabled, isFalse);
      expect(emailWidget.controller?.text, 'existing@roomee.vn');
    });
  });
}
