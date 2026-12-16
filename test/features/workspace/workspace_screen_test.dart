import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roomee/core/bloc/active_workspace/active_workspace_cubit.dart';
import 'package:roomee/core/bloc/locale/locale_cubit.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/permission/permission_cubit.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/screens/landlord_screen.dart';
import 'package:roomee/core/widgets/app_color_picker.dart';
import 'package:roomee/core/widgets/app_icon_picker.dart';
import 'package:roomee/core/widgets/app_image_picker.dart';
import 'package:roomee/core/widgets/filter/app_search_app_bar.dart';
import 'package:roomee/features/auth/data/auth_dto.dart';
import 'package:roomee/features/auth/data/auth_repository.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/general/presentation/bloc/general_bloc.dart';
import 'package:roomee/features/room/data/room_repository.dart';
import 'package:roomee/features/room/presentation/bloc/room_bloc.dart';
import 'package:roomee/features/workspace/data/workspace_repository.dart';
import 'package:roomee/features/workspace/presentation/bloc/workspace_bloc.dart';
import 'package:roomee/features/workspace/presentation/screens/detail_workspace_screen.dart';
import 'package:roomee/features/workspace/presentation/screens/list_workspace_screen.dart';
import 'package:roomee/features/workspace/presentation/screens/workspace_form_screen.dart';
import 'package:roomee/features/workspace/presentation/screens/workspace_screen.dart';
import 'package:roomee/features/workspace/presentation/widgets/workspace_switcher_sheet.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

class _FakeAuthRepo implements IAuthRepository {
  @override
  Future<AuthData> login(LoginRequest request) async =>
      const AuthData(token: 't', code: null);

  @override
  Future<AuthData> register(RegisterRequest request) async =>
      const AuthData(token: 't', code: null);

  @override
  Future<UserModel?> getCurrentUser() async => null;

  @override
  Future<UserModel?> syncUserProfile() async => null;

  @override
  Future<bool> isLoggedIn() async => false;

  @override
  Future<String?> getToken() async => null;

  @override
  Future<String?> getRefreshToken() async => null;

  @override
  Future<RefreshTokenResponse> refreshToken() async =>
      const RefreshTokenResponse(
        accessToken: 'fake_tok',
        refreshToken: 'fake_refresh_tok',
      );

  @override
  Future<void> logout() async {}

  @override
  Future<UserModel> updateProfile(UpdateProfileRequest request) async =>
      const UserModel(id: '1', email: 'test@example.com');

  @override
  Future<void> changePassword(ChangePasswordRequest request) async {}

  @override
  Future<void> resendOtp(String email) async {}

  @override
  Future<AuthData> verifyOtp({
    required String email,
    required String otp,
  }) async => const AuthData(token: 't', code: null);

  @override
  Future<void> forgotPassword(String email) async {}

  @override
  Future<String> verifyResetOtp({
    required String email,
    required String otp,
  }) async => 'token';

  @override
  Future<AuthData> resetPassword({
    required String resetToken,
    required String newPassword,
  }) async => const AuthData(token: 't', code: null);
}

class _FakeWorkspaceRepo implements IWorkspaceRepository {
  final List<WorkspaceModel> workspaces;
  final Map<int, PaginationModel<WorkspaceModel>>? pages;
  Map<String, dynamic>? lastUpdateData;

  _FakeWorkspaceRepo({this.workspaces = const [], this.pages});

  @override
  Future<PaginationModel<WorkspaceModel>> getWorkspaces({
    Map<String, dynamic>? queryParameters,
  }) async {
    final page = queryParameters?['page'] as int? ?? 1;
    if (pages != null && pages!.containsKey(page)) {
      return pages![page]!;
    }
    return PaginationModel(
      data: workspaces,
      total: workspaces.length,
      page: 1,
      limit: 20,
      totalPages: 1,
    );
  }

  @override
  Future<WorkspaceModel> getWorkspaceById(String id) async {
    return workspaces.first;
  }

  @override
  Future<WorkspaceModel> createWorkspace(Map<String, dynamic> data) async {
    return WorkspaceModel.fromJson({
      ...data,
      'id': 'ws-99',
      'userId': 'user-1',
    });
  }

  @override
  Future<WorkspaceModel> updateWorkspace(
    String id,
    Map<String, dynamic> data,
  ) async {
    lastUpdateData = data;
    final existingIndex = workspaces.indexWhere((w) => w.id == id);
    if (existingIndex != -1) {
      final existing = workspaces[existingIndex];
      final updated = existing.copyWith(
        status: data.containsKey('status')
            ? (data['status'] as num).toInt()
            : existing.status,
      );
      workspaces[existingIndex] = updated;
      return updated;
    }
    return WorkspaceModel.fromJson({...data, 'id': id, 'userId': 'user-1'});
  }

  @override
  Future<void> deleteWorkspace(String id) async {}
}

class _FakeRoomRepo implements IRoomRepository {
  @override
  Future<PaginationModel<RoomModel>> getRooms(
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
  Future<RoomModel> getRoomById(String workspaceId, String id) async {
    return RoomModel(id: id, workspaceId: workspaceId, code: 'TEST');
  }

  @override
  Future<List<RoomAmenitySourceModel>> getAmenitySourceRooms(
    String workspaceId,
  ) async {
    return const [];
  }

  @override
  Future<RoomModel> createRoom(
    String workspaceId,
    Map<String, dynamic> data,
  ) async {
    return RoomModel.fromJson({
      ...data,
      'id': 'room-1',
      'workspaceId': workspaceId,
    });
  }

  @override
  Future<RoomModel> updateRoom(
    String workspaceId,
    String id,
    Map<String, dynamic> data,
  ) async {
    return RoomModel.fromJson({...data, 'id': id, 'workspaceId': workspaceId});
  }

  @override
  Future<RoomModel> duplicateRoom(String workspaceId, String id) async {
    throw UnimplementedError();
  }

  @override
  Future<void> deleteRoom(String workspaceId, String id) async {}
}

Widget _buildTestApp({
  required Widget child,
  AuthBloc? authBloc,
  WorkspaceBloc? workspaceBloc,
  RoomBloc? roomBloc,
  ActiveWorkspaceCubit? activeWorkspaceCubit,
}) {
  return MultiBlocProvider(
    providers: [
      BlocProvider<LocaleCubit>(
        create: (_) => LocaleCubit(storage: const FlutterSecureStorage()),
      ),
      BlocProvider<GeneralBloc>(create: (_) => GeneralBloc()),
      if (workspaceBloc != null)
        BlocProvider<WorkspaceBloc>.value(value: workspaceBloc)
      else
        BlocProvider<WorkspaceBloc>(create: (_) => WorkspaceBloc()),
      if (roomBloc != null)
        BlocProvider<RoomBloc>.value(value: roomBloc)
      else
        BlocProvider<RoomBloc>(
          create: (_) => RoomBloc(repository: _FakeRoomRepo()),
        ),
      if (activeWorkspaceCubit != null)
        BlocProvider<ActiveWorkspaceCubit>.value(value: activeWorkspaceCubit)
      else
        BlocProvider<ActiveWorkspaceCubit>(
          create: (_) => ActiveWorkspaceCubit(
            repository: _FakeWorkspaceRepo(workspaces: const []),
          ),
        ),
      if (authBloc != null)
        BlocProvider<AuthBloc>.value(value: authBloc)
      else
        BlocProvider<AuthBloc>(
          create: (_) => AuthBloc(authRepository: _FakeAuthRepo()),
        ),
      BlocProvider<PermissionCubit>(create: (_) => PermissionCubit()),
    ],
    child: MaterialApp(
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
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLocalizations.preload();
  });

  group('WorkspaceScreen & ListWorkspaceScreen', () {
    testWidgets(
      'renders ListWorkspaceScreen with search bar, empty state, and FAB when no workspaces',
      (tester) async {
        final fakeRepo = _FakeWorkspaceRepo(workspaces: []);
        final workspaceBloc = WorkspaceBloc(repository: fakeRepo);

        await tester.pumpWidget(
          _buildTestApp(
            child: const WorkspaceScreen(),
            workspaceBloc: workspaceBloc,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(WorkspaceScreen), findsOneWidget);
        expect(find.byType(ListWorkspaceScreen), findsOneWidget);

        // Icon tìm kiếm và icon bộ lọc trên AppBar
        expect(find.byIcon(Icons.search_rounded), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(AppSearchAppBar),
            matching: find.byIcon(Icons.tune_rounded),
          ),
          findsOneWidget,
        );

        // Bấm vào icon tìm kiếm để mở Morphing AppBar
        await tester.tap(find.byIcon(Icons.search_rounded));
        await tester.pumpAndSettle();
        expect(find.text(t('searchWorkspaceHint')), findsOneWidget);

        // Trạng thái trống
        expect(find.byIcon(Icons.domain_disabled_rounded), findsOneWidget);
        expect(find.text(t('workspaceEmpty')), findsOneWidget);
        expect(find.text(t('workspaceSubtitle')), findsOneWidget);

        // Nút floating action button thêm mới
        expect(find.byType(FloatingActionButton), findsOneWidget);
        expect(find.byIcon(Icons.add), findsOneWidget);
      },
    );

    testWidgets('renders list of workspace cards when workspaces are loaded', (
      tester,
    ) async {
      const sampleWorkspace = WorkspaceModel(
        id: 'ws-1',
        userId: 'user-1',
        name: 'Nhà trọ Hoa Hồng',
        type: WorkspaceType.apartmentMiniHouse,
        area: 150.0,
        numberOfRooms: 15,
        provinceId: 1,
        wardId: 1,
        address: '123 Đường Láng',
        contactName: 'Bác Hoa',
        contactPhone: '0901234567',
        province: ProvinceModel(
          id: 1,
          code: 1,
          fullName: 'Hà Nội',
          codeName: 'hn',
        ),
        ward: WardModel(
          id: 1,
          code: 1,
          provinceId: 1,
          fullName: 'Phường Láng Thượng',
          codeName: 'lt',
        ),
      );

      final fakeRepo = _FakeWorkspaceRepo(workspaces: [sampleWorkspace]);
      final workspaceBloc = WorkspaceBloc(repository: fakeRepo);

      await tester.pumpWidget(
        _buildTestApp(
          child: const WorkspaceScreen(),
          workspaceBloc: workspaceBloc,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ListWorkspaceScreen), findsOneWidget);
      expect(
        find.text(t('common.totalRecords', {'count': '1'})),
        findsOneWidget,
      );
      expect(
        find.text(t('common.showOf', {'count': '1', 'total': '1'})),
        findsOneWidget,
      );
      expect(find.text('Nhà trọ Hoa Hồng'), findsOneWidget);
      expect(find.text('150.0 m²'), findsOneWidget);
      expect(find.text('15 phòng'), findsOneWidget);
      expect(find.text('Bác Hoa - 0901234567'), findsOneWidget);
      expect(
        find.text('123 Đường Láng, Phường Láng Thượng, Hà Nội'),
        findsOneWidget,
      );

      // Menu ba chấm ở góc phải của card item
      final menuButton = find.byType(PopupMenuButton<String>);
      expect(menuButton, findsOneWidget);

      // Bấm vào nút menu ba chấm
      await tester.tap(menuButton);
      await tester.pumpAndSettle();

      // Xác nhận 3 option xuất hiện: Xem chi tiết, Chỉnh sửa, Xóa
      expect(find.text(t('actionViewDetail')), findsOneWidget);
      expect(find.text(t('actionEdit')), findsOneWidget);
      expect(find.text(t('actionDelete')), findsOneWidget);

      // Chọn option Xóa -> hiển thị hộp thoại xác nhận
      await tester.tap(find.text(t('actionDelete')));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text(t('deleteConfirmTitle')), findsOneWidget);
      expect(find.text(t('cancel')), findsOneWidget);

      // Bấm Hủy đóng dialog
      await tester.tap(find.text(t('cancel')));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets(
      'workspace card shows switch and toggling from true to false shows confirm dialog',
      (tester) async {
        final sampleWorkspace = WorkspaceModel(
          id: 'ws-1',
          userId: 'user-1',
          name: 'Nhà trọ Hoa Hồng',
          type: WorkspaceType.apartmentMiniHouse,
          area: 150.0,
          numberOfRooms: 15,
          status: 1,
          provinceId: 1,
          wardId: 1,
          address: '123 Đường Láng',
          contactName: 'Bác Hoa',
          contactPhone: '0901234567',
          province: const ProvinceModel(
            id: 1,
            code: 1,
            fullName: 'Hà Nội',
            codeName: 'hn',
          ),
          ward: const WardModel(
            id: 1,
            code: 1,
            provinceId: 1,
            fullName: 'Phường Láng Thượng',
            codeName: 'lt',
          ),
        );

        final fakeRepo = _FakeWorkspaceRepo(workspaces: [sampleWorkspace]);
        final workspaceBloc = WorkspaceBloc(repository: fakeRepo);

        await tester.pumpWidget(
          _buildTestApp(
            child: const WorkspaceScreen(),
            workspaceBloc: workspaceBloc,
          ),
        );
        await tester.pumpAndSettle();

        final switchFinder = find.byType(Switch);
        expect(switchFinder, findsOneWidget);
        expect(tester.widget<Switch>(switchFinder).value, isTrue);

        // Gạt switch từ true sang false -> Hiển thị confirm dialog
        await tester.tap(switchFinder);
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text(t('workspaceStatusConfirmTitle')), findsOneWidget);
        expect(
          find.text(
            t('workspaceStatusDeactivateConfirm', {'name': 'Nhà trọ Hoa Hồng'}),
          ),
          findsOneWidget,
        );
        expect(find.text(t('actionDeactivate')), findsOneWidget);
        expect(find.text(t('cancel')), findsOneWidget);

        // Bấm Hủy -> Không đổi trạng thái
        await tester.tap(find.text(t('cancel')));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.widget<Switch>(switchFinder).value, isTrue);

        // Gạt switch lại và xác nhận Tạm dừng
        await tester.tap(switchFinder);
        await tester.pumpAndSettle();

        await tester.tap(find.text(t('actionDeactivate')));
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      },
    );

    testWidgets(
      'toggling switch from false to true activates directly without confirm dialog',
      (tester) async {
        final sampleInactive = WorkspaceModel(
          id: 'ws-1',
          userId: 'user-1',
          name: 'Nhà trọ Tạm Dừng',
          type: WorkspaceType.rentedRoom,
          area: 100.0,
          numberOfRooms: 5,
          status: 0,
          provinceId: 1,
          wardId: 1,
          address: '123 Đường Láng',
          contactName: 'Bác Hoa',
          contactPhone: '0901234567',
          province: const ProvinceModel(
            id: 1,
            code: 1,
            fullName: 'Hà Nội',
            codeName: 'hn',
          ),
          ward: const WardModel(
            id: 1,
            code: 1,
            provinceId: 1,
            fullName: 'Phường Láng Thượng',
            codeName: 'lt',
          ),
        );

        final fakeRepo = _FakeWorkspaceRepo(workspaces: [sampleInactive]);
        final workspaceBloc = WorkspaceBloc(repository: fakeRepo);

        await tester.pumpWidget(
          _buildTestApp(
            child: const WorkspaceScreen(),
            workspaceBloc: workspaceBloc,
          ),
        );
        await tester.pumpAndSettle();

        final switchFinder = find.byType(Switch);
        expect(tester.widget<Switch>(switchFinder).value, isFalse);

        // Gạt switch từ false sang true -> Kích hoạt ngay, không hiện dialog
        await tester.tap(switchFinder);
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsNothing);
        expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
      },
    );

    testWidgets(
      'tapping Workspace item in LandlordScreen opens switcher sheet, selects workspace to switch to Manage Rentals, and opens ListWorkspaceScreen via See All',
      (tester) async {
        FlutterSecureStorage.setMockInitialValues({});
        const ws1 = WorkspaceModel(
          id: 'ws-1',
          userId: 'user-1',
          name: 'Nhà trọ Minh Khai',
          code: 'KT001',
          icon: 'apartment',
          color: '#092E5D',
          area: 120,
          numberOfRooms: 10,
          provinceId: 1,
          wardId: 1,
          address: '45 Minh Khai',
          contactName: 'Bác Chủ',
          contactPhone: '0901234567',
          status: 1,
        );
        const ws2 = WorkspaceModel(
          id: 'ws-2',
          userId: 'user-1',
          name: 'Chung cư mini Cầu Giấy',
          code: 'KT002',
          icon: 'home',
          color: '#ED6B25',
          area: 200,
          numberOfRooms: 15,
          provinceId: 1,
          wardId: 1,
          address: '12 Cầu Giấy',
          contactName: 'Bác Chủ',
          contactPhone: '0901234567',
          status: 0,
        );

        final fakeAuth = _FakeAuthRepo();
        final authBloc = AuthBloc(authRepository: fakeAuth);
        authBloc.emit(
          const Authenticated(
            token: 'fake_tok',
            user: UserModel(
              id: '1',
              email: 'landlord@roomee.vn',
              role: UserRole.landlord,
            ),
          ),
        );

        final fakeWsRepo = _FakeWorkspaceRepo(workspaces: [ws1, ws2]);
        final activeWorkspaceCubit = ActiveWorkspaceCubit(
          repository: fakeWsRepo,
        );
        addTearDown(activeWorkspaceCubit.close);
        addTearDown(authBloc.close);
        final router = createAppRouter(initialLocation: AppRoutes.landlord);

        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<LocaleCubit>(
                create: (_) =>
                    LocaleCubit(storage: const FlutterSecureStorage()),
              ),
              BlocProvider<GeneralBloc>(create: (_) => GeneralBloc()),
              BlocProvider<WorkspaceBloc>(
                create: (_) => WorkspaceBloc(repository: fakeWsRepo),
              ),
              BlocProvider<RoomBloc>(
                create: (_) => RoomBloc(repository: _FakeRoomRepo()),
              ),
              BlocProvider<ActiveWorkspaceCubit>.value(
                value: activeWorkspaceCubit,
              ),
              BlocProvider<AuthBloc>.value(value: authBloc),
              BlocProvider<PermissionCubit>(create: (_) => PermissionCubit()),
            ],
            child: MaterialApp.router(
              routerConfig: router,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: const [Locale('vi'), Locale('en')],
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.byType(LandlordScreen), findsOneWidget);
        // Bình thường ListWorkspaceScreen không hiển thị sẵn trong tab
        expect(find.byType(ListWorkspaceScreen), findsNothing);

        // Mặc định tự chọn workspace đầu tiên (KT001) trên Bottom Bar
        expect(find.text('KT001'), findsOneWidget);

        // Nhấn vào item Workspace (KT001) trên Bottom Navigation Bar -> mở WorkspaceSwitcherSheet
        await tester.tap(find.text('KT001'));
        await tester.pumpAndSettle();

        expect(find.byType(WorkspaceSwitcherSheet), findsOneWidget);
        expect(find.text(t('workspaceSeeAllOption')), findsOneWidget);
        expect(find.text('Nhà trọ Minh Khai'), findsOneWidget);
        expect(find.text('Chung cư mini Cầu Giấy'), findsOneWidget);
        expect(find.text(t('workspaceStatusInactive')), findsOneWidget);

        // Chọn KT002 -> đóng sheet, cập nhật bottom bar thành KT002 và chuyển sang tab Quản lý trọ
        await tester.tap(find.text('Chung cư mini Cầu Giấy'));
        await tester.pumpAndSettle();

        expect(find.byType(WorkspaceSwitcherSheet), findsNothing);
        expect(find.text('KT002'), findsWidgets);
        expect(find.text(t('navManageRentals')), findsWidgets);

        // Mở lại sheet và bấm "Xem tất cả" -> mở ListWorkspaceScreen có nút Back
        await tester.tap(find.text('KT002').last);
        await tester.pumpAndSettle();
        expect(find.byType(WorkspaceSwitcherSheet), findsOneWidget);

        await tester.tap(find.text(t('workspaceSeeAllOption')));
        await tester.pumpAndSettle();

        expect(find.byType(ListWorkspaceScreen), findsOneWidget);
        expect(find.byType(FloatingActionButton), findsOneWidget);

        // Nhấn nút Back -> quay lại LandlordScreen
        final backButton = find.byIcon(Icons.arrow_back_ios_new);
        expect(backButton, findsOneWidget);
        await tester.tap(backButton);
        await tester.pumpAndSettle();

        expect(find.byType(ListWorkspaceScreen), findsNothing);
        expect(find.byType(LandlordScreen), findsOneWidget);
      },
    );

    testWidgets(
      'WorkspaceSwitcherSheet auto-scrolls to the active workspace in a long list',
      (tester) async {
        FlutterSecureStorage.setMockInitialValues({
          'active_workspace_id': 'ws-20',
        });
        final manyWorkspaces = List.generate(
          25,
          (i) => WorkspaceModel(
            id: 'ws-${i + 1}',
            userId: 'user-1',
            name: 'Khu trọ số ${i + 1}',
            code: 'KT${(i + 1).toString().padLeft(3, '0')}',
            area: 100,
            numberOfRooms: 10,
            provinceId: 1,
            wardId: 1,
            address: 'Địa chỉ ${i + 1}',
            contactName: 'Chủ trọ',
            contactPhone: '0901234567',
          ),
        );

        final fakeWsRepo = _FakeWorkspaceRepo(workspaces: manyWorkspaces);
        final activeWorkspaceCubit = ActiveWorkspaceCubit(
          repository: fakeWsRepo,
        );
        addTearDown(activeWorkspaceCubit.close);
        await activeWorkspaceCubit.loadWorkspaces();

        expect(activeWorkspaceCubit.state.activeWorkspace?.id, 'ws-20');

        await tester.pumpWidget(
          _buildTestApp(
            activeWorkspaceCubit: activeWorkspaceCubit,
            child: Builder(
              builder: (context) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => WorkspaceSwitcherSheet.show(context),
                  child: const Text('Open Switcher'),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Switcher'));
        await tester.pumpAndSettle();

        expect(find.byType(WorkspaceSwitcherSheet), findsOneWidget);
        // Item thứ 20 (KT020) phải được tự động scroll vào vùng nhìn thấy
        expect(find.text('Khu trọ số 20'), findsOneWidget);
        expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
      },
    );

    testWidgets(
      'Bottom tab Quản lý trọ defaults to Statistics; Room Management opens via sidebar',
      (tester) async {
        FlutterSecureStorage.setMockInitialValues({});
        final authBloc = AuthBloc(authRepository: _FakeAuthRepo());
        authBloc.emit(
          const Authenticated(
            token: 'fake_tok',
            user: UserModel(
              id: '1',
              email: 'landlord@roomee.vn',
              role: UserRole.landlord,
            ),
          ),
        );

        final fakeWsRepo = _FakeWorkspaceRepo(workspaces: const []);
        final activeWorkspaceCubit = ActiveWorkspaceCubit(
          repository: fakeWsRepo,
        );
        addTearDown(activeWorkspaceCubit.close);
        addTearDown(authBloc.close);

        await tester.pumpWidget(
          _buildTestApp(
            child: const LandlordScreen(),
            authBloc: authBloc,
            activeWorkspaceCubit: activeWorkspaceCubit,
          ),
        );
        await tester.pumpAndSettle();

        // Bottom bar hiển thị nhãn mặc định "Workspace" khi chưa có khu trọ nào
        expect(find.text(t('navWorkspace')), findsOneWidget);

        // Chuyển sang tab Quản lý trọ -> mặc định là Thống kê
        await tester.tap(find.text(t('navManageRentals')));
        await tester.pumpAndSettle();

        expect(find.text(t('sidebarStatistics')), findsWidgets);
        expect(find.text(t('noWorkspaceSelectedTitle')), findsNothing);

        // Mở drawer -> chọn Quản lý phòng trọ
        await tester.tap(find.byIcon(Icons.menu_rounded));
        await tester.pumpAndSettle();
        expect(find.text(t('sidebarRooms')), findsOneWidget);

        await tester.tap(find.text(t('sidebarRooms')));
        await tester.pumpAndSettle();

        expect(find.text(t('noWorkspaceSelectedTitle')), findsOneWidget);
        expect(find.text(t('selectWorkspaceButton')), findsOneWidget);

        // Nhấn nút "Chọn khu trọ" -> mở WorkspaceSwitcherSheet
        await tester.tap(find.text(t('selectWorkspaceButton')));
        await tester.pumpAndSettle();

        expect(find.byType(WorkspaceSwitcherSheet), findsOneWidget);
        expect(find.text(t('workspaceSeeAllOption')), findsOneWidget);
      },
    );

    testWidgets(
      'WorkspaceFormScreen in create mode renders form fields properly',
      (tester) async {
        await tester.pumpWidget(
          _buildTestApp(child: const WorkspaceFormScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.byType(WorkspaceFormScreen), findsOneWidget);
        expect(find.text(t('createWorkspaceTitle')), findsOneWidget);
        expect(find.text(t('fields.workspaceName')), findsOneWidget);
        expect(find.text(t('fields.workspaceCode')), findsOneWidget);
        expect(find.text(t('fields.workspaceIcon')), findsOneWidget);
        expect(find.text(t('fields.workspaceColor')), findsOneWidget);
        expect(find.text(t('fields.workspaceType')), findsOneWidget);
        expect(find.text(t('fields.workspaceArea')), findsOneWidget);
        expect(find.text(t('fields.numberOfRooms')), findsNothing);
        expect(find.text(t('fields.workspaceAddress')), findsOneWidget);
        expect(find.text(t('fields.contactName')), findsOneWidget);
        expect(find.text(t('fields.contactPhone')), findsOneWidget);
        expect(find.text(t('common.createButton')), findsOneWidget);
      },
    );

    testWidgets(
      'DetailWorkspaceScreen renders details and navigates to edit mode',
      (tester) async {
        const sampleWorkspace = WorkspaceModel(
          id: 'ws-1',
          userId: 'user-1',
          name: 'Nhà trọ Minh Khai',
          type: WorkspaceType.apartmentMiniHouse,
          area: 120.0,
          numberOfRooms: 10,
          provinceId: 1,
          wardId: 1,
          address: '45 Minh Khai',
          description: 'Phòng trọ cao cấp có gác xép',
          contactName: 'Bác Chủ Trọ',
          contactPhone: '0987654321',
          contactZalo: '0987654321',
          province: ProvinceModel(
            id: 1,
            code: 1,
            fullName: 'Hà Nội',
            codeName: 'hn',
          ),
          ward: WardModel(
            id: 1,
            code: 1,
            provinceId: 1,
            fullName: 'Phường Minh Khai',
            codeName: 'mk',
          ),
        );

        await tester.pumpWidget(
          _buildTestApp(
            child: const DetailWorkspaceScreen(workspace: sampleWorkspace),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DetailWorkspaceScreen), findsOneWidget);
        expect(find.text(t('detailWorkspaceTitle')), findsOneWidget);
        expect(find.text('Nhà trọ Minh Khai'), findsOneWidget);
        expect(find.text('120.0 m²'), findsOneWidget);
        expect(find.text('10 phòng'), findsOneWidget);
        expect(find.text('45 Minh Khai'), findsOneWidget);
        expect(find.text('Phường Minh Khai'), findsOneWidget);
        expect(find.text('Hà Nội'), findsOneWidget);
        expect(find.text('Bác Chủ Trọ'), findsOneWidget);
        expect(find.text('0987654321'), findsWidgets);
        expect(find.text('Phòng trọ cao cấp có gác xép'), findsOneWidget);
        expect(find.byIcon(Icons.edit_outlined), findsWidgets);

        // Nút xóa hiển thị trên AppBar
        final deleteIconButton = find.byTooltip(t('actionDelete'));
        expect(deleteIconButton, findsOneWidget);

        // Nhấn nút xóa trên AppBar -> hiển thị hộp thoại xác nhận xóa
        await tester.tap(deleteIconButton);
        await tester.pumpAndSettle();

        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text(t('deleteConfirmTitle')), findsOneWidget);
        expect(find.text(t('cancel')), findsOneWidget);

        await tester.tap(find.text(t('cancel')));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
      },
    );

    testWidgets(
      'WorkspaceFormScreen in edit mode pre-populates existing data',
      (tester) async {
        const sampleWorkspace = WorkspaceModel(
          id: 'ws-1',
          userId: 'user-1',
          name: 'Nhà trọ Đã Có Sẵn',
          code: 'NTDCS',
          icon: 'star',
          color: '#ED6B25',
          type: WorkspaceType.dormitory,
          area: 85.5,
          numberOfRooms: 6,
          provinceId: 1,
          wardId: 1,
          address: '77 Xã Đàn',
          description: 'Gần trường đại học',
          contactName: 'Anh Quản Lý',
          contactPhone: '0912345678',
          contactZalo: '0912345678',
          province: ProvinceModel(
            id: 1,
            code: 1,
            fullName: 'Hà Nội',
            codeName: 'hn',
          ),
          ward: WardModel(
            id: 1,
            code: 1,
            provinceId: 1,
            fullName: 'Phường Phương Liên',
            codeName: 'pl',
          ),
        );

        await tester.pumpWidget(
          _buildTestApp(
            child: const WorkspaceFormScreen(workspace: sampleWorkspace),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(WorkspaceFormScreen), findsOneWidget);
        expect(find.text(t('editWorkspaceTitle')), findsOneWidget);
        expect(find.text(t('common.saveChanges')), findsOneWidget);
        expect(find.text('Nhà trọ Đã Có Sẵn'), findsWidgets);
        expect(find.text('NTDCS'), findsWidgets);
        expect(find.text('85.5'), findsOneWidget);
        expect(find.text(t('fields.numberOfRooms')), findsNothing);
        expect(find.text('77 Xã Đàn'), findsOneWidget);
        expect(find.text('Anh Quản Lý'), findsOneWidget);
        expect(find.text('0912345678'), findsWidgets);
      },
    );

    test('FunctionHelper.suggestShortCode and UpperCaseAlphanumericFormatter work properly', () {
      expect(FunctionHelper.suggestShortCode('Nhà trọ Minh Khai'), 'NTMK');
      expect(
        FunctionHelper.suggestShortCode('Chung cư mini Cầu Giấy Skyline'),
        'CCMCGS',
      );
      expect(FunctionHelper.suggestShortCode('Test 1'), 'T1');
      expect(FunctionHelper.suggestShortCode('Skyline'), 'SKYLIN');
      expect(FunctionHelper.suggestShortCode('   '), '');
      expect(FunctionHelper.stripDiacritics('Đà Nẵng'), 'Da Nang');

      const formatter = UpperCaseAlphanumericFormatter(maxLength: 6);
      final formatted = formatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(text: 'đà-nẵng 123'),
      );
      expect(formatted.text, 'DANANG');

      const numberFormatter = ThousandsSeparatorInputFormatter();
      final grouped = numberFormatter.formatEditUpdate(
        TextEditingValue.empty,
        const TextEditingValue(
          text: '1500000',
          selection: TextSelection.collapsed(offset: 7),
        ),
      );
      expect(grouped.text, '1.500.000');
      expect(FunctionHelper.parseGroupedInt(grouped.text), 1500000);
    });

    testWidgets(
      'WorkspaceFormScreen auto-suggests code from name and opens icon picker sheet',
      (tester) async {
        await tester.pumpWidget(
          _buildTestApp(child: const WorkspaceFormScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.byType(AppIconPicker), findsOneWidget);
        expect(find.byType(AppColorPicker), findsOneWidget);

        final nameField = find.widgetWithText(
          TextFormField,
          t('fields.workspaceName'),
        );
        await tester.enterText(nameField, 'Nhà trọ Cầu Giấy');
        await tester.pumpAndSettle();

        expect(find.text('NTCG'), findsWidgets);

        // Mở bottom sheet chọn icon đầy đủ
        final seeAllFinder = find.text(
          t('workspaceSeeAllIcons', {
            'count': '${AppIconCatalog.icons.length}',
          }),
        );
        await tester.ensureVisible(seeAllFinder);
        await tester.tap(seeAllFinder);
        await tester.pumpAndSettle();

        expect(find.byType(AppIconPickerSheet), findsOneWidget);
        expect(find.text(t('workspacePickIconTitle')), findsOneWidget);
      },
    );

    testWidgets(
      'WorkspaceFormScreen renders optional AppImagePicker and submits without requiring images',
      (tester) async {
        final fakeWsRepo = _FakeWorkspaceRepo(
          workspaces: [
            const WorkspaceModel(
              id: 'ws-edit-img',
              userId: 'user-1',
              type: WorkspaceType.rentedRoom,
              name: 'Nhà trọ Hình Ảnh',
              code: 'NTHA',
              area: 100,
              numberOfRooms: 5,
              provinceId: 1,
              province: ProvinceModel(
                id: 1,
                code: 79,
                fullName: 'TP HCM',
                codeName: 'hcm',
              ),
              wardId: 10,
              ward: WardModel(
                id: 10,
                code: 1,
                provinceId: 1,
                fullName: 'Phường 1',
                codeName: 'p1',
              ),
              address: '123 Đường ABC',
              contactName: 'Anh A',
              contactPhone: '0901234567',
              images: [
                ImageModel(
                  id: 'img-1',
                  path: 'v1/roomee/a@b.com/NTHA_ws-edit-img/landlord_a@b.com/a.png',
                  url: 'https://example.com/a.png',
                ),
              ],
            ),
          ],
        );
        final wsBloc = WorkspaceBloc(repository: fakeWsRepo);
        addTearDown(wsBloc.close);

        // Test trực tiếp với GoRouter có route nền để context.pop(true) hoạt động khi submit
        final router = createAppRouter(initialLocation: AppRoutes.workspace);
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<LocaleCubit>(
                create: (_) =>
                    LocaleCubit(storage: const FlutterSecureStorage()),
              ),
              BlocProvider<GeneralBloc>(create: (_) => GeneralBloc()),
              BlocProvider<WorkspaceBloc>.value(value: wsBloc),
              BlocProvider<ActiveWorkspaceCubit>(
                create: (_) => ActiveWorkspaceCubit(repository: fakeWsRepo),
              ),
              BlocProvider<AuthBloc>(
                create: (_) => AuthBloc(authRepository: _FakeAuthRepo()),
              ),
            ],
            child: MaterialApp.router(
              routerConfig: router,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: const [Locale('vi'), Locale('en')],
            ),
          ),
        );
        await tester.pumpAndSettle();
        router.push(
          AppRoutes.editWorkspace,
          extra: fakeWsRepo.workspaces.first,
        );
        await tester.pumpAndSettle();

        final pickerFinder = find.byType(AppImagePicker);
        expect(pickerFinder, findsOneWidget);
        expect(find.text(t('fields.workspaceImages')), findsOneWidget);
        expect(
          find.text(t('imagePickerCount', {'count': '1', 'max': '10'})),
          findsOneWidget,
        );

        // Xóa ảnh sẵn có để xác nhận trường ảnh là optional khi submit
        await tester.ensureVisible(pickerFinder);
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(
          find.text(t('imagePickerCount', {'count': '0', 'max': '10'})),
          findsOneWidget,
        );

        final submitBtn = find.widgetWithText(ElevatedButton, t('saveChanges'));
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        expect(fakeWsRepo.lastUpdateData, isNotNull);
        expect(fakeWsRepo.lastUpdateData?['images'], isEmpty);
      },
    );

    test('WorkspaceBloc loads first page and appends data on WorkspaceLoadMoreEvent', () async {
      const ws1 = WorkspaceModel(
        id: 'ws-1',
        userId: 'user-1',
        name: 'Nhà trọ 1',
        area: 50,
        numberOfRooms: 5,
        provinceId: 1,
        wardId: 1,
        address: 'Địa chỉ 1',
        contactName: 'Người quản lý 1',
        contactPhone: '0901',
      );
      const ws2 = WorkspaceModel(
        id: 'ws-2',
        userId: 'user-1',
        name: 'Nhà trọ 2',
        area: 60,
        numberOfRooms: 6,
        provinceId: 1,
        wardId: 1,
        address: 'Địa chỉ 2',
        contactName: 'Người quản lý 2',
        contactPhone: '0902',
      );

      final bloc = WorkspaceBloc(
        repository: _FakeWorkspaceRepo(
          pages: {
            1: const PaginationModel(
              data: [ws1],
              total: 2,
              page: 1,
              limit: 1,
              totalPages: 2,
            ),
            2: const PaginationModel(
              data: [ws2],
              total: 2,
              page: 2,
              limit: 1,
              totalPages: 2,
            ),
          },
        ),
      );

      bloc.add(const WorkspaceLoadEvent());
      await expectLater(
        bloc.stream,
        emitsInOrder([
          isA<WorkspaceLoading>(),
          predicate<WorkspaceLoaded>(
            (s) =>
                s.workspaces.length == 1 &&
                s.workspaces.first.id == 'ws-1' &&
                s.total == 2 &&
                s.page == 1 &&
                !s.hasReachedMax &&
                !s.isLoadingMore,
          ),
        ]),
      );

      bloc.add(const WorkspaceLoadMoreEvent());
      await expectLater(
        bloc.stream,
        emitsInOrder([
          predicate<WorkspaceLoaded>(
            (s) => s.isLoadingMore && s.workspaces.length == 1,
          ),
          predicate<WorkspaceLoaded>(
            (s) =>
                !s.isLoadingMore &&
                s.workspaces.length == 2 &&
                s.workspaces.last.id == 'ws-2' &&
                s.page == 2 &&
                s.hasReachedMax,
          ),
        ]),
      );

      await bloc.close();
    });
  });
}
