import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/bloc/active_workspace/active_workspace_cubit.dart';
import 'package:roomee/core/bloc/locale/locale_cubit.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/network/api_client.dart';
import 'package:roomee/core/permission/permission_cubit.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/screens/no_internet_screen.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/general/presentation/bloc/general_bloc.dart';
import 'package:roomee/features/role/presentation/bloc/role_bloc.dart';
import 'package:roomee/features/room/presentation/bloc/room_bloc.dart';
import 'package:roomee/features/workspace/presentation/bloc/workspace_bloc.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppLocalizations.preload();
  Locale initialLocale = const Locale('vi');

  const storage = FlutterSecureStorage();
  final savedCode = await storage.read(key: 'app_locale');
  if (savedCode == 'en' || savedCode == 'vi') {
    initialLocale = Locale(savedCode!);
  }

  final authBloc = AuthBloc()..add(const AuthCheckEvent());
  // Tạo sau ApiClient bên dưới để repository dùng đúng client đã cấu hình.
  late final PermissionCubit permissionCubit;
  final realtimeClient = RealtimeClient(
    storage: storage,
    onSessionRevoked: () {
      authBloc.add(const AuthCheckEvent());
    },
    onAuthError: () {
      authBloc.add(const AuthCheckEvent());
    },
  );

  // Hook tự động đăng xuất khi gặp lỗi 401 Unauthorized từ bất kỳ API nào,
  // và hiển thị màn hình NoInternetScreen khi mất mạng mà không bị đăng xuất
  ApiClient(
    onUnauthorized: () {
      authBloc.add(const AuthLogoutEvent());
    },
    onForbidden: () => permissionCubit.refresh(),
    onNetworkError: () {
      final context = rootNavigatorKey.currentContext;
      if (context != null) {
        NoInternetScreen.show(context);
      }
    },
    getSocketId: () => realtimeClient.socketId,
  );
  permissionCubit = PermissionCubit(storage: storage);

  runApp(
    MyApp(
      initialLocale: initialLocale,
      authBloc: authBloc,
      permissionCubit: permissionCubit,
      realtimeClient: realtimeClient,
    ),
  );
}

class MyApp extends StatefulWidget {
  final Locale initialLocale;
  final GoRouter? router;
  final AuthBloc? authBloc;
  final GeneralBloc? generalBloc;
  final WorkspaceBloc? workspaceBloc;
  final RoomBloc? roomBloc;
  final RoleBloc? roleBloc;
  final ActiveWorkspaceCubit? activeWorkspaceCubit;
  final PermissionCubit? permissionCubit;
  final IRealtimeClient? realtimeClient;

  const MyApp({
    super.key,
    this.initialLocale = const Locale('vi'),
    this.router,
    this.authBloc,
    this.generalBloc,
    this.workspaceBloc,
    this.roomBloc,
    this.roleBloc,
    this.activeWorkspaceCubit,
    this.permissionCubit,
    this.realtimeClient,
  });

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  late final AuthBloc _authBloc;
  late final ActiveWorkspaceCubit _activeWorkspaceCubit;
  late final PermissionCubit _permissionCubit;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _authBloc = widget.authBloc ?? (AuthBloc()..add(const AuthCheckEvent()));
    _activeWorkspaceCubit =
        widget.activeWorkspaceCubit ??
        ActiveWorkspaceCubit(realtimeClient: widget.realtimeClient);
    _permissionCubit = widget.permissionCubit ?? PermissionCubit();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Khi ứng dụng chuyển từ Background lên Foreground:
      // Tự động kích hoạt AuthCheckEvent() để làm mới thông tin mới nhất từ server
      // và nối lại socket nếu đang bị ngắt
      _authBloc.add(const AuthCheckEvent());
      if (_authBloc.state is Authenticated) {
        _permissionCubit.refresh();
        if (widget.realtimeClient?.isConnected == false) {
          widget.realtimeClient?.connect();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => LocaleCubit(initialLocale: widget.initialLocale),
        ),
        BlocProvider(create: (_) => widget.generalBloc ?? GeneralBloc()),
        BlocProvider(
          create: (_) =>
              widget.workspaceBloc ??
              WorkspaceBloc(realtimeClient: widget.realtimeClient),
        ),
        BlocProvider(
          create: (_) =>
              widget.roomBloc ??
              RoomBloc(realtimeClient: widget.realtimeClient),
        ),
        BlocProvider(
          create: (_) =>
              widget.roleBloc ??
              RoleBloc(realtimeClient: widget.realtimeClient),
        ),
        BlocProvider.value(value: _activeWorkspaceCubit),
        BlocProvider.value(value: _permissionCubit),
        BlocProvider.value(value: _authBloc),
      ],
      child: BlocListener<AuthBloc, AuthState>(
        listener: (context, state) {
          if (state is Authenticated) {
            widget.realtimeClient?.connect();
            _permissionCubit.load();
          } else if (state is Unauthenticated) {
            widget.realtimeClient?.disconnect();
            _activeWorkspaceCubit.clear();
            _permissionCubit.clear();
          }
        },
        child: BlocBuilder<LocaleCubit, Locale>(
        builder: (context, locale) {
          return MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.mainTheme,
            locale: locale,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            routerConfig: widget.router ?? appRouter,
          );
        },
      ),
      ),
    );
  }
}
