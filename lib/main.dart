import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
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
import 'package:roomee/core/permission/permission_route_guard.dart';
import 'package:roomee/core/push/push_service.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/screens/no_internet_screen.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/chat/presentation/bloc/chat_badge_cubit.dart';
import 'package:roomee/features/chat/presentation/screens/conversation_screen.dart';
import 'package:roomee/features/general/presentation/bloc/general_bloc.dart';
import 'package:roomee/features/notification/notification_navigator.dart';
import 'package:roomee/features/notification/presentation/bloc/notification_badge_cubit.dart';
import 'package:roomee/features/role/presentation/bloc/role_bloc.dart';
import 'package:roomee/features/room/presentation/bloc/room_bloc.dart';
import 'package:roomee/features/workspace/presentation/bloc/workspace_bloc.dart';
import 'package:roomee/firebase_options.dart';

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
  permissionCubit = PermissionCubit(
    storage: storage,
    realtimeClient: realtimeClient,
  );
  IPushService? pushService;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    final service = PushService(
      isConversationShowing: ConversationScreen.isShowing,
    );
    await service.init();
    pushService = service;
  } on UnsupportedError {
    // Nền tảng chưa cấu hình Firebase (web, desktop, iOS trước cụm 5) → bỏ qua push.
  } catch (e) {
    debugPrint('[PushService] Init failed: $e');
  }

  runApp(
    MyApp(
      initialLocale: initialLocale,
      authBloc: authBloc,
      permissionCubit: permissionCubit,
      realtimeClient: realtimeClient,
      pushService: pushService,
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
  final NotificationBadgeCubit? notificationBadgeCubit;
  final ChatBadgeCubit? chatBadgeCubit;
  final IRealtimeClient? realtimeClient;
  final IPushService? pushService;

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
    this.notificationBadgeCubit,
    this.chatBadgeCubit,
    this.realtimeClient,
    this.pushService,
  });

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  late final AuthBloc _authBloc;
  late final ActiveWorkspaceCubit _activeWorkspaceCubit;
  late final PermissionCubit _permissionCubit;
  late final NotificationBadgeCubit _notificationBadgeCubit;
  late final ChatBadgeCubit _chatBadgeCubit;
  PermissionState? _lastPermissions;
  StreamSubscription<void>? _pushForegroundSub;
  StreamSubscription<PushPayload>? _pushTapSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _authBloc = widget.authBloc ?? (AuthBloc()..add(const AuthCheckEvent()));
    _activeWorkspaceCubit =
        widget.activeWorkspaceCubit ??
        ActiveWorkspaceCubit(realtimeClient: widget.realtimeClient);
    _permissionCubit =
        widget.permissionCubit ??
        PermissionCubit(realtimeClient: widget.realtimeClient);
    _notificationBadgeCubit =
        widget.notificationBadgeCubit ??
        NotificationBadgeCubit(realtimeClient: widget.realtimeClient);
    _chatBadgeCubit =
        widget.chatBadgeCubit ??
        ChatBadgeCubit(realtimeClient: widget.realtimeClient);

    if (widget.pushService != null) {
      _pushForegroundSub = widget.pushService!.onForegroundMessage.listen((_) {
        _notificationBadgeCubit.refresh();
        _chatBadgeCubit.refresh();
      });
      _pushTapSub = widget.pushService!.onTap.listen(_handlePushTap);
    }
  }

  @override
  void dispose() {
    _pushForegroundSub?.cancel();
    _pushTapSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _handlePushTap(PushPayload payload) {
    if (!mounted || _authBloc.state is! Authenticated) return;
    final navContext = (widget.router ?? appRouter)
        .routerDelegate
        .navigatorKey
        .currentContext;
    if (navContext == null || !navContext.mounted) return;
    NotificationNavigator.openFromPush(navContext, payload);
  }

  void _consumePendingPush() {
    if (!mounted ||
        _authBloc.state is! Authenticated ||
        !_permissionCubit.state.isLoaded) {
      return;
    }
    final pending = widget.pushService?.consumePending();
    if (pending == null) return;
    _handlePushTap(pending);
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
        _notificationBadgeCubit.refresh();
        _chatBadgeCubit.refresh();
        if (widget.realtimeClient?.isConnected == false) {
          widget.realtimeClient?.connect();
        }
      }
    }
  }

  /// Quyền vừa đổi (realtime / resync / resume): rời màn không còn quyền, làm mới switcher.
  void _onPermissionsChanged(PermissionState current) {
    if (current.isLoaded && _authBloc.state is Authenticated) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _consumePendingPush(),
      );
    }
    final previous = _lastPermissions;
    _lastPermissions = current;
    if (previous == null || !previous.isLoaded || !current.isLoaded) return;

    _chatBadgeCubit.refresh();
    enforcePermissionChange(
      router: widget.router ?? appRouter,
      previous: previous,
      current: current,
      activeWorkspaceId: _activeWorkspaceCubit.state.activeWorkspace?.id,
    );
    if (!setEquals(
      previous.byWorkspace.keys.toSet(),
      current.byWorkspace.keys.toSet(),
    )) {
      _activeWorkspaceCubit.refreshWorkspaces();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        // Cho các Bloc tạo theo route (vd. StaffRoleBloc) nghe realtime.
        if (widget.realtimeClient != null)
          RepositoryProvider<IRealtimeClient>.value(
            value: widget.realtimeClient!,
          ),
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
        BlocProvider.value(value: _notificationBadgeCubit),
        BlocProvider.value(value: _chatBadgeCubit),
        BlocProvider.value(value: _authBloc),
      ],
      child: MultiBlocListener(
        listeners: [
          BlocListener<AuthBloc, AuthState>(
            listenWhen: (previous, current) =>
                previous.runtimeType != current.runtimeType,
            listener: (context, state) {
              if (state is Authenticated) {
                widget.realtimeClient?.connect();
                _permissionCubit.load();
                _notificationBadgeCubit.load();
                _chatBadgeCubit.load();
                widget.pushService?.register(
                  locale: context.read<LocaleCubit>().state.languageCode,
                );
                if (_permissionCubit.state.isLoaded) {
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => _consumePendingPush(),
                  );
                }
              } else if (state is Unauthenticated) {
                widget.realtimeClient?.disconnect();
                widget.pushService?.unregister();
                _activeWorkspaceCubit.clear();
                _permissionCubit.clear();
                _notificationBadgeCubit.clear();
                _chatBadgeCubit.clear();
              }
            },
          ),
          BlocListener<LocaleCubit, Locale>(
            listenWhen: (previous, current) =>
                previous.languageCode != current.languageCode,
            listener: (context, locale) {
              if (_authBloc.state is Authenticated) {
                widget.pushService?.syncLocale(locale.languageCode);
              }
            },
          ),
          BlocListener<PermissionCubit, PermissionState>(
            listener: (context, state) => _onPermissionsChanged(state),
          ),
        ],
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
