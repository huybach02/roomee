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
import 'package:roomee/core/screens/home_screen.dart';
import 'package:roomee/core/screens/landlord_screen.dart';
import 'package:roomee/core/screens/tenant_screen.dart';
import 'package:roomee/features/auth/data/auth_dto.dart';
import 'package:roomee/features/auth/data/auth_repository.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/home/presentation/widgets/home_feed_view.dart';
import 'package:roomee/features/workspace/data/workspace_repository.dart';
import 'package:roomee/features/workspace/presentation/bloc/workspace_bloc.dart';
import 'package:roomee/utils/constanst.dart';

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
        accessToken: 'new_token',
        refreshToken: 'new_refresh',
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
  }) async => const AuthData(token: 'token', code: null);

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
  }) async => const AuthData(token: 'token', code: null);
}

class _FakeWorkspaceRepo implements IWorkspaceRepository {
  final List<WorkspaceModel> workspaces;
  final bool throwError;

  const _FakeWorkspaceRepo({
    this.workspaces = const [],
    this.throwError = false,
  });

  @override
  Future<PaginationModel<WorkspaceModel>> getWorkspaces({
    Map<String, dynamic>? queryParameters,
  }) async {
    if (throwError) throw Exception('network error');
    return PaginationModel(
      data: workspaces,
      total: workspaces.length,
      page: 1,
      limit: 20,
      totalPages: 1,
    );
  }

  @override
  Future<WorkspaceModel> getWorkspaceById(String id) =>
      throw UnimplementedError();

  @override
  Future<WorkspaceModel> createWorkspace(Map<String, dynamic> data) =>
      throw UnimplementedError();

  @override
  Future<WorkspaceModel> updateWorkspace(
    String id,
    Map<String, dynamic> data,
  ) => throw UnimplementedError();

  @override
  Future<void> deleteWorkspace(String id) async {}
}

void main() {
  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await AppLocalizations.preload();
  });

  const delegates = [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];

  Widget buildTestableWidget({
    required AuthBloc authBloc,
    required String initialLocation,
    IWorkspaceRepository? workspaceRepository,
  }) {
    final router = createAppRouter(initialLocation: initialLocation);
    return MultiBlocProvider(
      providers: [
        BlocProvider<AuthBloc>.value(value: authBloc),
        BlocProvider<LocaleCubit>(create: (_) => LocaleCubit()),
        BlocProvider<WorkspaceBloc>(create: (_) => WorkspaceBloc()),
        BlocProvider<ActiveWorkspaceCubit>(
          create: (_) => ActiveWorkspaceCubit(
            repository: workspaceRepository ?? _FakeWorkspaceRepo(),
          ),
        ),
        BlocProvider<PermissionCubit>(create: (_) => PermissionCubit()),
      ],
      child: MaterialApp.router(
        locale: const Locale('vi'),
        localizationsDelegates: delegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    );
  }

  group('WrapperScreen Redirection', () {
    testWidgets('redirects tenant with hasContract == false to HomeScreen', (
      tester,
    ) async {
      final fakeRepo = _FakeAuthRepo();
      final authBloc = AuthBloc(authRepository: fakeRepo);

      authBloc.emit(
        const Authenticated(
          user: UserModel(
            id: '1',
            email: 'tenant_no_contract@roomee.vn',
            role: UserRole.tenant,
            hasContract: false,
          ),
          token: 'token',
        ),
      );

      await tester.pumpWidget(
        buildTestableWidget(
          authBloc: authBloc,
          initialLocation: AppRoutes.wrapper,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(HomeScreen), findsOneWidget);
      expect(find.byType(HomeFeedView), findsOneWidget);

      authBloc.close();
    });

    testWidgets('redirects tenant with hasContract == true to TenantScreen', (
      tester,
    ) async {
      final fakeRepo = _FakeAuthRepo();
      final authBloc = AuthBloc(authRepository: fakeRepo);

      authBloc.emit(
        const Authenticated(
          user: UserModel(
            id: '2',
            email: 'tenant_with_contract@roomee.vn',
            role: UserRole.tenant,
            hasContract: true,
          ),
          token: 'token',
        ),
      );

      await tester.pumpWidget(
        buildTestableWidget(
          authBloc: authBloc,
          initialLocation: AppRoutes.wrapper,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(TenantScreen), findsOneWidget);
      expect(find.byType(HomeFeedView), findsOneWidget);

      authBloc.close();
    });

    testWidgets('redirects landlord to LandlordScreen', (tester) async {
      final fakeRepo = _FakeAuthRepo();
      final authBloc = AuthBloc(authRepository: fakeRepo);

      authBloc.emit(
        const Authenticated(
          user: UserModel(
            id: '3',
            email: 'landlord@roomee.vn',
            role: UserRole.landlord,
          ),
          token: 'token',
        ),
      );

      await tester.pumpWidget(
        buildTestableWidget(
          authBloc: authBloc,
          initialLocation: AppRoutes.wrapper,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LandlordScreen), findsOneWidget);
      expect(find.byType(HomeFeedView), findsOneWidget);

      authBloc.close();
    });

    testWidgets('redirects landlord with workspace to Manage Rentals tab', (
      tester,
    ) async {
      final fakeRepo = _FakeAuthRepo();
      final authBloc = AuthBloc(authRepository: fakeRepo);

      authBloc.emit(
        const Authenticated(
          user: UserModel(
            id: '3',
            email: 'landlord@roomee.vn',
            role: UserRole.landlord,
          ),
          token: 'token',
        ),
      );

      await tester.pumpWidget(
        buildTestableWidget(
          authBloc: authBloc,
          initialLocation: AppRoutes.wrapper,
          workspaceRepository: const _FakeWorkspaceRepo(
            workspaces: [
              WorkspaceModel(
                id: 'ws-1',
                userId: '3',
                name: 'Nhà trọ Minh Khai',
                code: 'KT001',
                area: 100,
                provinceId: 1,
                wardId: 1,
                address: '12 Minh Khai',
                contactName: 'Chủ trọ',
                contactPhone: '0901234567',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LandlordScreen), findsOneWidget);
      expect(find.text(t('sidebarStatistics')), findsWidgets);
      expect(find.text(t('landlordDashboardTitle')), findsNothing);

      authBloc.close();
    });

    testWidgets('falls back to home tab when workspace load fails', (
      tester,
    ) async {
      final fakeRepo = _FakeAuthRepo();
      final authBloc = AuthBloc(authRepository: fakeRepo);

      authBloc.emit(
        const Authenticated(
          user: UserModel(
            id: '3',
            email: 'landlord@roomee.vn',
            role: UserRole.landlord,
          ),
          token: 'token',
        ),
      );

      await tester.pumpWidget(
        buildTestableWidget(
          authBloc: authBloc,
          initialLocation: AppRoutes.wrapper,
          workspaceRepository: const _FakeWorkspaceRepo(throwError: true),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LandlordScreen), findsOneWidget);
      expect(find.byType(HomeFeedView), findsOneWidget);
      expect(find.text(t('sidebarStatistics')), findsNothing);

      authBloc.close();
    });

    testWidgets('redirects staff to LandlordScreen', (tester) async {
      final fakeRepo = _FakeAuthRepo();
      final authBloc = AuthBloc(authRepository: fakeRepo);

      authBloc.emit(
        const Authenticated(
          user: UserModel(
            id: '4',
            email: 'staff@roomee.vn',
            role: UserRole.staff,
          ),
          token: 'token',
        ),
      );

      await tester.pumpWidget(
        buildTestableWidget(
          authBloc: authBloc,
          initialLocation: AppRoutes.wrapper,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(LandlordScreen), findsOneWidget);

      authBloc.close();
    });
  });
}
