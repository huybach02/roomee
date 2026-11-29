import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/bloc/locale/locale_cubit.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/network/network_sentinel.dart';
import 'package:roomee/core/network/api_client.dart';
import 'package:roomee/core/offline/datasource/data_units_preloader.dart';
import 'package:roomee/core/offline/hive/cache_boxes.dart';
import 'package:roomee/core/offline/hive/hive_initializer.dart';
import 'package:roomee/core/offline/hive/sync_mutation_store.dart';
import 'package:roomee/core/offline/sync/sync_engine.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/screens/no_internet_screen.dart';
import 'package:roomee/features/auth/data/auth_local_datasource.dart';
import 'package:roomee/features/auth/data/auth_repository.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/general/data/general_repository.dart';
import 'package:roomee/features/general/presentation/bloc/general_bloc.dart';
import 'package:roomee/features/workspace/data/workspace_repository.dart';
import 'package:roomee/features/workspace/presentation/bloc/workspace_bloc.dart';
import 'package:roomee/utils/constanst.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final cacheBoxes = await HiveInitializer.initialize();
  await AppLocalizations.preload();
  await DataUnitsPreloader.seedIfEmpty(cacheBoxes);
  Locale initialLocale = const Locale('vi');

  const storage = FlutterSecureStorage();
  final savedCode = await storage.read(key: 'app_locale');
  if (savedCode == 'en' || savedCode == 'vi') {
    initialLocale = Locale(savedCode!);
  }

  // Dọn các phiếu đồng bộ quá hạn (TTL) để không tồn đọng dữ liệu cũ trên máy
  unawaited(
    HiveSyncMutationStore(
      box: cacheBoxes[HiveBoxNames.syncMutations],
    ).purgeExpired(maxAge: syncMutationTtl),
  );

  final authRepository = AuthRepository(cacheBoxes: cacheBoxes);
  final authBloc = AuthBloc(authRepository: authRepository)
    ..add(const AuthCheckEvent());

  // Hook tự động đăng xuất khi gặp lỗi 401 Unauthorized từ bất kỳ API nào,
  // và hiển thị màn hình NoInternetScreen khi mất mạng mà không bị đăng xuất
  ApiClient(
    onUnauthorized: () {
      // Hết phiên tự động: giữ lại sổ phiếu để gửi tiếp khi đăng nhập lại
      authBloc.add(const AuthLogoutEvent(preservePendingChanges: true));
    },
    onNetworkError: () {
      final context = rootNavigatorKey.currentContext;
      if (context != null) {
        NoInternetScreen.show(context);
      }
    },
  );

  // Khởi động Lính canh mạng (Network Sentinel) lắng nghe trạng thái kết nối thời gian thực
  final sentinel = NetworkSentinel.instance..initialize();

  // Một SyncEngine duy nhất cho cả tài khoản: một callback mạng, một khoá,
  // một hàng đợi mutation và một request /general/sync cho mọi module.
  final syncEngine = SyncEngine(
    getAccountId: () async => (await AuthLocalDataSource().getUser())?.id,
    syncMutationStore: HiveSyncMutationStore(
      box: cacheBoxes[HiveBoxNames.syncMutations],
    ),
    networkSentinel: sentinel,
  );

  sentinel.statusNotifier.addListener(() {
    if (sentinel.isOnline) {
      if (NoInternetScreen.isShowing) {
        final context = rootNavigatorKey.currentContext;
        if (context != null) {
          NoInternetScreen.hide(context);
        }
      }
      final interceptor = ApiClient.instance.authInterceptor;
      if (interceptor != null && interceptor.hasPendingRequests) {
        unawaited(interceptor.retryPendingQueue());
      }
    }
  });

  runApp(
    MyApp(
      initialLocale: initialLocale,
      authBloc: authBloc,
      cacheBoxes: cacheBoxes,
      syncEngine: syncEngine,
    ),
  );
}

class MyApp extends StatefulWidget {
  final Locale initialLocale;
  final GoRouter? router;
  final AuthBloc? authBloc;
  final GeneralBloc? generalBloc;
  final WorkspaceBloc? workspaceBloc;
  final CacheBoxes? cacheBoxes;
  final SyncEngine? syncEngine;

  const MyApp({
    super.key,
    this.initialLocale = const Locale('vi'),
    this.router,
    this.authBloc,
    this.generalBloc,
    this.workspaceBloc,
    this.cacheBoxes,
    this.syncEngine,
  });

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> with WidgetsBindingObserver {
  late final AuthBloc _authBloc;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _authBloc = widget.authBloc ?? (AuthBloc()..add(const AuthCheckEvent()));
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
      _authBloc.add(const AuthCheckEvent());
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => LocaleCubit(initialLocale: widget.initialLocale),
        ),
        if (widget.generalBloc != null)
          BlocProvider.value(value: widget.generalBloc!)
        else
          BlocProvider(
            lazy: false,
            create: (_) => GeneralBloc(
              repository: widget.cacheBoxes != null
                  ? GeneralRepository.fromBoxes(widget.cacheBoxes!)
                  : GeneralRepository(),
            )..add(const GeneralProvincesLoadEvent()),
          ),
        BlocProvider.value(value: _authBloc),
      ],
      child: BlocBuilder<AuthBloc, AuthState>(
        buildWhen: (prev, curr) {
          final prevUserId = prev is Authenticated ? prev.user?.id : null;
          final currUserId = curr is Authenticated ? curr.user?.id : null;
          return prevUserId != currUserId;
        },
        builder: (context, authState) {
          final sessionKey = authState is Authenticated
              ? (authState.user?.id ?? 'authenticated')
              : 'guest';

          return MultiBlocProvider(
            key: ValueKey(sessionKey),
            providers: [
              if (widget.workspaceBloc != null)
                BlocProvider.value(value: widget.workspaceBloc!)
              else
                BlocProvider(
                  create: (_) => WorkspaceBloc(
                    repository: widget.cacheBoxes != null
                        ? WorkspaceRepository.fromBoxes(
                            widget.cacheBoxes!,
                            syncEngine: widget.syncEngine,
                          )
                        : WorkspaceRepository(),
                  ),
                ),
              // Sau này có thêm module mới (Room, Contract, Invoice...), chỉ cần thêm 1 dòng ở đây:
              // BlocProvider(create: (_) => RoomBloc(...)),
              // BlocProvider(create: (_) => ContractBloc(...)),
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
          );
        },
      ),
    );

    final cacheBoxes = widget.cacheBoxes;
    if (cacheBoxes == null) {
      return app;
    }

    return RepositoryProvider.value(value: cacheBoxes, child: app);
  }
}
