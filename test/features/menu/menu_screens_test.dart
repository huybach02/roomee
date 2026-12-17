import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/bloc/locale/locale_cubit.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/auth/data/auth_dto.dart';
import 'package:roomee/features/auth/data/auth_repository.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/general/data/general_repository.dart';
import 'package:roomee/features/general/presentation/bloc/general_bloc.dart';
import 'package:roomee/features/menu/presentation/screens/change_password_screen.dart';
import 'package:roomee/features/menu/presentation/screens/menu_screen.dart';
import 'package:roomee/features/menu/presentation/screens/profile_edit_screen.dart';
import 'package:roomee/features/menu/presentation/screens/profile_screen.dart';
import 'package:roomee/utils/constanst.dart';

class _FakeAuthRepo implements IAuthRepository {
  UserModel? currentUser;
  bool loggedIn = true;
  bool loggedOut = false;
  UpdateProfileRequest? lastUpdateRequest;
  ChangePasswordRequest? lastChangePasswordRequest;
  ApiException? updateProfileError;
  ApiException? changePasswordError;

  _FakeAuthRepo({this.currentUser});

  @override
  Future<UserModel?> getCurrentUser() async => currentUser;

  @override
  Future<UserModel?> syncUserProfile() async => currentUser;

  @override
  Future<bool> isLoggedIn() async => loggedIn;

  @override
  Future<String?> getToken() async => 'access_token';

  @override
  Future<String?> getRefreshToken() async => 'refresh_token';

  @override
  Future<RefreshTokenResponse> refreshToken() async =>
      const RefreshTokenResponse(
        accessToken: 'new_access',
        refreshToken: 'new_refresh',
      );

  @override
  Future<void> logout() async {
    loggedOut = true;
    loggedIn = false;
  }

  @override
  Future<UserModel> updateProfile(UpdateProfileRequest request) async {
    lastUpdateRequest = request;
    if (updateProfileError != null) throw updateProfileError!;
    final updated = (currentUser ?? const UserModel(id: 'u1', email: 'a@b.com'))
        .copyWith(
          fullName: request.fullName,
          phoneNumber: request.phoneNumber,
          bio: request.bio,
          gender: request.gender,
        );
    currentUser = updated;
    return updated;
  }

  @override
  Future<void> changePassword(ChangePasswordRequest request) async {
    lastChangePasswordRequest = request;
    if (changePasswordError != null) throw changePasswordError!;
  }

  @override
  Future<AuthData> login(LoginRequest request) async =>
      const AuthData(token: 't', code: null);

  @override
  Future<AuthData> register(RegisterRequest request) async =>
      const AuthData(token: 't', code: null);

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
  }) async => 'reset';

  @override
  Future<AuthData> resetPassword({
    required String resetToken,
    required String newPassword,
  }) async => const AuthData(token: 't', code: null);
}

class _FakeGeneralRepo implements IGeneralRepository {
  @override
  Future<List<ProvinceModel>> getProvinces() async => const [
        ProvinceModel(id: 1, code: 1, fullName: 'Hà Nội', codeName: 'ha_noi'),
      ];

  @override
  Future<List<WardModel>> getWardsByProvince(int provinceId) async => const [
        WardModel(
          id: 10,
          code: 10,
          provinceId: 1,
          fullName: 'Phường Ba Đình',
          codeName: 'ba_dinh',
        ),
      ];
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await AppLocalizations.preload();
  });

  const sampleUser = UserModel(
    id: 'user-1',
    email: 'landlord@roomee.vn',
    fullName: 'Nguyễn Minh Hoàng',
    phoneNumber: '0912345678',
    bio: 'Chủ nhà trọ thân thiện',
    gender: Gender.male,
    role: UserRole.landlord,
  );

  Widget buildTestApp({
    required AuthBloc authBloc,
    required _FakeAuthRepo authRepo,
    LocaleCubit? localeCubit,
    String initialLocation = '/menu',
  }) {
    final router = GoRouter(
      initialLocation: initialLocation,
      routes: [
        GoRoute(
          path: '/menu',
          builder: (_, _) => const Scaffold(body: MenuScreen()),
        ),
        GoRoute(
          path: AppRoutes.profile,
          builder: (_, _) => const ProfileScreen(),
        ),
        GoRoute(
          path: AppRoutes.editProfile,
          builder: (_, _) => ProfileEditScreen(authRepository: authRepo),
        ),
        GoRoute(
          path: AppRoutes.changePassword,
          builder: (_, _) => ChangePasswordScreen(authRepository: authRepo),
        ),
        GoRoute(
          path: AppRoutes.welcome,
          builder: (_, _) => const Scaffold(body: Text('Welcome')),
        ),
      ],
    );

    final effectiveLocaleCubit = localeCubit ?? LocaleCubit();

    return MultiBlocProvider(
      providers: [
        BlocProvider<LocaleCubit>.value(value: effectiveLocaleCubit),
        BlocProvider<AuthBloc>.value(value: authBloc),
        BlocProvider<GeneralBloc>(
          create: (_) => GeneralBloc(repository: _FakeGeneralRepo()),
        ),
      ],
      child: BlocBuilder<LocaleCubit, Locale>(
        builder: (context, locale) {
          return MaterialApp.router(
            locale: locale,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: router,
          );
        },
      ),
    );
  }

  group('MenuScreen', () {
    testWidgets(
      'displays profile header, settings, version, switches language, and confirms logout',
      (tester) async {
        final fakeRepo = _FakeAuthRepo(currentUser: sampleUser);
        final authBloc = AuthBloc(authRepository: fakeRepo)
          ..add(const AuthCheckEvent());
        final localeCubit = LocaleCubit(initialLocale: const Locale('vi'));
        addTearDown(() {
          authBloc.close();
          localeCubit.close();
        });
        // Menu dài hơn khung mặc định 800x600 → nới chiều cao để mọi dòng đều được dựng.
        tester.view.physicalSize = const Size(800, 1400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          buildTestApp(
            authBloc: authBloc,
            authRepo: fakeRepo,
            localeCubit: localeCubit,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Nguyễn Minh Hoàng'), findsOneWidget);
        expect(find.text('landlord@roomee.vn'), findsOneWidget);
        expect(find.text('Roomee phiên bản $appVersion'), findsOneWidget);
        expect(find.text('Thông báo'), findsOneWidget);

        // Đổi ngôn ngữ sang English qua bottom sheet
        await tester.tap(find.text('Ngôn ngữ'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('English'));
        await tester.pumpAndSettle();

        expect(localeCubit.state.languageCode, 'en');
        expect(find.text('Account & Security'), findsOneWidget);
        expect(find.text('Roomee version $appVersion'), findsOneWidget);

        // Đổi lại tiếng Việt để test nhất quán cho các test sau
        await tester.tap(find.text('Language'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tiếng Việt'));
        await tester.pumpAndSettle();
        expect(localeCubit.state.languageCode, 'vi');

        // Đăng xuất qua AppConfirmDialog -> hủy không logout
        await tester.tap(find.text('Đăng xuất'));
        await tester.pumpAndSettle();
        expect(find.text('Bạn có chắc chắn muốn đăng xuất khỏi tài khoản này không?'), findsOneWidget);

        await tester.tap(find.text('Hủy'));
        await tester.pumpAndSettle();
        expect(fakeRepo.loggedOut, isFalse);

        // Đăng xuất -> xác nhận -> logout
        await tester.tap(find.text('Đăng xuất'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Đăng xuất'));
        await tester.pumpAndSettle();
        expect(fakeRepo.loggedOut, isTrue);
        expect(authBloc.state, isA<Unauthenticated>());
      },
    );
  });

  group('ProfileScreen & ProfileEditScreen', () {
    testWidgets('views profile and updates user info in AuthBloc', (
      tester,
    ) async {
      final fakeRepo = _FakeAuthRepo(currentUser: sampleUser);
      final authBloc = AuthBloc(authRepository: fakeRepo)
        ..add(const AuthCheckEvent());
      addTearDown(authBloc.close);

      await tester.pumpWidget(
        buildTestApp(
          authBloc: authBloc,
          authRepo: fakeRepo,
          initialLocation: AppRoutes.profile,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Nguyễn Minh Hoàng'), findsWidgets);
      expect(find.text('0912345678'), findsOneWidget);
      expect(find.text('Chủ nhà trọ thân thiện'), findsOneWidget);

      // Mở màn hình chỉnh sửa từ AppBar
      await tester.tap(find.byTooltip('Chỉnh sửa hồ sơ'));
      await tester.pumpAndSettle();

      // Cập nhật họ tên
      final nameField = find.widgetWithText(AppTextField, 'Nguyễn Minh Hoàng');
      await tester.enterText(nameField, 'Nguyễn Hoàng Bảo');

      // Bấm Lưu thay đổi
      final saveBtn = find.widgetWithText(AppButton, 'Lưu thay đổi');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(fakeRepo.lastUpdateRequest?.fullName, 'Nguyễn Hoàng Bảo');
      expect(authBloc.state, isA<Authenticated>());
      expect(
        (authBloc.state as Authenticated).user?.fullName,
        'Nguyễn Hoàng Bảo',
      );
      expect(find.text('Nguyễn Hoàng Bảo'), findsWidgets);
    });
  });

  group('ChangePasswordScreen', () {
    testWidgets('validates inputs and submits change password request', (
      tester,
    ) async {
      final fakeRepo = _FakeAuthRepo(currentUser: sampleUser);
      final authBloc = AuthBloc(authRepository: fakeRepo)
        ..add(const AuthCheckEvent());
      addTearDown(authBloc.close);

      await tester.pumpWidget(
        buildTestApp(
          authBloc: authBloc,
          authRepo: fakeRepo,
          initialLocation: '/menu',
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Đổi mật khẩu'));
      await tester.pumpAndSettle();

      final fields = find.byType(AppTextField);
      expect(fields, findsNWidgets(3));

      // Nhập mật khẩu mới giống mật khẩu cũ -> báo lỗi
      await tester.enterText(fields.at(0), 'oldpass123');
      await tester.enterText(fields.at(1), 'oldpass123');
      await tester.enterText(fields.at(2), 'oldpass123');

      final submitBtn = find.widgetWithText(AppButton, 'Cập nhật mật khẩu');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(
        find.text('Mật khẩu mới phải khác mật khẩu hiện tại'),
        findsOneWidget,
      );
      expect(fakeRepo.lastChangePasswordRequest, isNull);

      // Nhập hợp lệ -> gửi API và quay về Menu
      await tester.enterText(fields.at(1), 'newpass123');
      await tester.enterText(fields.at(2), 'newpass123');
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(fakeRepo.lastChangePasswordRequest?.currentPassword, 'oldpass123');
      expect(fakeRepo.lastChangePasswordRequest?.newPassword, 'newpass123');
      expect(find.byType(MenuScreen), findsOneWidget);
    });
  });
}
