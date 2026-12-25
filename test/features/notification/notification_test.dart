import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/permission/permission_cubit.dart';
import 'package:roomee/core/permission/workspace_permission.dart';
import 'package:roomee/core/push/push_service.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/features/notification/data/notification_repository.dart';
import 'package:roomee/features/notification/notification_navigator.dart';
import 'package:roomee/features/notification/presentation/bloc/notification_badge_cubit.dart';
import 'package:roomee/features/notification/presentation/bloc/notification_bloc.dart';
import 'package:roomee/features/notification/presentation/screens/notification_list_screen.dart';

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

  void emitNotification({
    String action = RealtimeAction.created,
    Object? data,
  }) => _events.add(
    RealtimeEvent(
      entity: RealtimeEntity.notification,
      action: action,
      data: data,
    ),
  );

  @override
  void dispose() {
    _events.close();
    _resyncs.close();
  }
}

class _FakeNotificationRepository implements INotificationRepository {
  List<NotificationModel> items;
  int unreadCount;
  int unreadCountCalls = 0;
  final List<String> markedRead = [];
  int markAllCalls = 0;

  _FakeNotificationRepository({this.items = const [], this.unreadCount = 0});

  @override
  Future<PaginationModel<NotificationModel>> getNotifications({
    Map<String, dynamic>? queryParameters,
  }) async {
    return PaginationModel(
      data: items,
      total: items.length,
      page: 1,
      limit: 20,
      totalPages: 1,
    );
  }

  @override
  Future<NotificationModel> getNotificationById(String id) async =>
      items.firstWhere((n) => n.id == id);

  @override
  Future<int> getUnreadCount() async {
    unreadCountCalls++;
    return unreadCount;
  }

  @override
  Future<int> markRead(String id) async {
    markedRead.add(id);
    unreadCount = unreadCount > 0 ? unreadCount - 1 : 0;
    return unreadCount;
  }

  @override
  Future<int> markAllRead() async {
    markAllCalls++;
    unreadCount = 0;
    return 0;
  }

  final List<({String token, String? locale})> registeredTokens = [];

  @override
  Future<void> registerDeviceToken(String fcmToken, {String? locale}) async {
    registeredTokens.add((token: fcmToken, locale: locale));
  }
}

NotificationModel _notification(
  String id, {
  String type = 'roleAssignment.assigned',
  bool isRead = false,
  bool withWorkspace = true,
  bool workspaceDeleted = false,
}) {
  return NotificationModel(
    id: id,
    type: type,
    title: 'Tiêu đề $id',
    body: 'Nội dung $id',
    workspace: withWorkspace
        ? NotificationWorkspaceModel(
            id: 'ws-1',
            name: 'Khu Bình Thạnh',
            code: 'KBT',
            color: '#ED6B25',
            isDeleted: workspaceDeleted,
          )
        : null,
    isRead: isRead,
    createdAt: DateTime.utc(2026, 12, 17, 3, 30),
  );
}

const _window = Duration(milliseconds: 10);

void main() {
  setUpAll(() async {
    await AppLocalizations.preload();
  });

  group('NotificationBadgeCubit', () {
    test('load lấy số chưa đọc từ server', () async {
      final repo = _FakeNotificationRepository(unreadCount: 3);
      final cubit = NotificationBadgeCubit(repository: repo);
      addTearDown(cubit.close);

      await cubit.load();

      expect(cubit.state, 3);
    });

    test('realtime có unreadCount → cập nhật ngay, không gọi API', () async {
      final repo = _FakeNotificationRepository(unreadCount: 1);
      final realtime = _FakeRealtimeClient();
      final cubit = NotificationBadgeCubit(
        repository: repo,
        realtimeClient: realtime,
        coalescerWindow: _window,
      );
      addTearDown(() {
        cubit.close();
        realtime.dispose();
      });
      await cubit.load();
      final callsAfterLoad = repo.unreadCountCalls;

      realtime.emitNotification(data: {'unreadCount': 7});
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(cubit.state, 7);
      expect(repo.unreadCountCalls, callsAfterLoad);
    });

    test('realtime không kèm số → gọi lại API', () async {
      final repo = _FakeNotificationRepository(unreadCount: 1);
      final realtime = _FakeRealtimeClient();
      final cubit = NotificationBadgeCubit(
        repository: repo,
        realtimeClient: realtime,
        coalescerWindow: _window,
      );
      addTearDown(() {
        cubit.close();
        realtime.dispose();
      });
      await cubit.load();

      repo.unreadCount = 4;
      realtime.emitNotification(action: RealtimeAction.bulkChanged);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(cubit.state, 4);
    });

    test('clear → 0 và bỏ qua realtime cho tới lần load sau', () async {
      final repo = _FakeNotificationRepository(unreadCount: 2);
      final realtime = _FakeRealtimeClient();
      final cubit = NotificationBadgeCubit(
        repository: repo,
        realtimeClient: realtime,
        coalescerWindow: _window,
      );
      addTearDown(() {
        cubit.close();
        realtime.dispose();
      });
      await cubit.load();

      cubit.clear();
      realtime.emitNotification(data: {'unreadCount': 9});
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(cubit.state, 0);
    });
  });

  group('NotificationBloc', () {
    test('đánh dấu đã đọc: cập nhật item và badge', () async {
      final repo = _FakeNotificationRepository(
        items: [_notification('n1'), _notification('n2')],
        unreadCount: 2,
      );
      final badge = NotificationBadgeCubit(repository: repo);
      final bloc = NotificationBloc(repository: repo, badgeCubit: badge);
      addTearDown(() {
        bloc.close();
        badge.close();
      });
      await badge.load();

      bloc.add(const NotificationLoadEvent());
      await bloc.stream.firstWhere((s) => s is NotificationLoaded);

      bloc.add(const NotificationMarkReadEvent('n1'));
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      final state = bloc.state as NotificationLoaded;
      expect(state.notifications.first.isRead, isTrue);
      expect(state.notifications.last.isRead, isFalse);
      expect(repo.markedRead, ['n1']);
      expect(badge.state, 1);
    });

    test('đọc tất cả: mọi item đã đọc, badge về 0', () async {
      final repo = _FakeNotificationRepository(
        items: [_notification('n1'), _notification('n2')],
        unreadCount: 2,
      );
      final badge = NotificationBadgeCubit(repository: repo);
      final bloc = NotificationBloc(repository: repo, badgeCubit: badge);
      addTearDown(() {
        bloc.close();
        badge.close();
      });
      await badge.load();

      bloc.add(const NotificationLoadEvent());
      await bloc.stream.firstWhere((s) => s is NotificationLoaded);
      bloc.add(const NotificationMarkAllReadEvent());
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      final state = bloc.state as NotificationLoaded;
      expect(state.notifications.every((n) => n.isRead), isTrue);
      expect(repo.markAllCalls, 1);
      expect(badge.state, 0);
    });

    test('realtime created → tải lại danh sách', () async {
      final repo = _FakeNotificationRepository(items: [_notification('n1')]);
      final realtime = _FakeRealtimeClient();
      final bloc = NotificationBloc(
        repository: repo,
        realtimeClient: realtime,
        coalescerWindow: _window,
      );
      addTearDown(() {
        bloc.close();
        realtime.dispose();
      });

      bloc.add(const NotificationLoadEvent());
      await bloc.stream.firstWhere((s) => s is NotificationLoaded);

      repo.items = [_notification('n2'), _notification('n1')];
      realtime.emitNotification(data: {'unreadCount': 2});
      final next = await bloc.stream.firstWhere(
        (s) => s is NotificationLoaded && s.notifications.length == 2,
      );

      expect((next as NotificationLoaded).notifications.first.id, 'n2');
    });
  });

  group('NotificationListScreen', () {
    Widget buildApp(NotificationBloc bloc, {PermissionCubit? permissionCubit}) {
      final app = MaterialApp(
        locale: const Locale('vi'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: BlocProvider<NotificationBloc>.value(
          value: bloc,
          child: const NotificationListScreen(),
        ),
      );
      if (permissionCubit == null) return app;
      return BlocProvider<PermissionCubit>.value(
        value: permissionCubit,
        child: app,
      );
    }

    testWidgets('hiện workspace của từng thông báo, bấm thì đánh dấu đã đọc', (
      tester,
    ) async {
      final repo = _FakeNotificationRepository(
        items: [
          _notification('n1'),
          _notification('n2', isRead: true, workspaceDeleted: true),
          _notification('n3', isRead: true, withWorkspace: false),
        ],
        unreadCount: 1,
      );
      final bloc = NotificationBloc(repository: repo);
      addTearDown(bloc.close);

      await tester.pumpWidget(buildApp(bloc));
      await tester.pumpAndSettle();

      expect(find.text('Thông báo'), findsOneWidget);
      expect(find.text('Tiêu đề n1'), findsOneWidget);
      expect(find.text('KBT'), findsNWidgets(2));
      expect(find.text('Khu Bình Thạnh'), findsOneWidget);
      expect(find.text('Khu Bình Thạnh (đã xoá)'), findsOneWidget);
      expect(find.text('Đọc tất cả'), findsOneWidget);

      await tester.tap(find.text('Tiêu đề n1'));
      await tester.pumpAndSettle();

      expect(repo.markedRead, ['n1']);
      expect(find.text('Đọc tất cả'), findsNothing);
    });

    testWidgets('không còn quyền vào workspace → cảnh báo, không mở màn', (
      tester,
    ) async {
      final repo = _FakeNotificationRepository(
        items: [_notification('n1', type: 'staff.created')],
        unreadCount: 1,
      );
      final bloc = NotificationBloc(repository: repo);
      final permissionCubit = PermissionCubit(
        initialState: PermissionState.fromList(const [
          WorkspacePermission(workspaceId: 'ws-khac', isOwner: true),
        ]),
      );
      addTearDown(() {
        bloc.close();
        permissionCubit.close();
      });

      await tester.pumpWidget(buildApp(bloc, permissionCubit: permissionCubit));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tiêu đề n1'));
      await tester.pumpAndSettle();

      expect(repo.markedRead, ['n1']);
      expect(
        find.text('Bạn không còn quyền truy cập khu trọ của thông báo này'),
        findsOneWidget,
      );
    });

    testWidgets('danh sách trống', (tester) async {
      final bloc = NotificationBloc(repository: _FakeNotificationRepository());
      addTearDown(bloc.close);

      await tester.pumpWidget(buildApp(bloc));
      await tester.pumpAndSettle();

      expect(find.text('Chưa có thông báo nào'), findsOneWidget);
      expect(find.text('Đọc tất cả'), findsNothing);
    });
  });

  group('PushPayload & NotificationNavigator.openFromPush', () {
    test('PushPayload parse chuẩn chuỗi rỗng thành null và roundtrip JSON', () {
      final payload = PushPayload.fromMap({
        'notificationId': 'n-1',
        'type': 'staff.created',
        'workspaceId': '',
        'entityId': 's-1',
      });

      expect(payload.notificationId, 'n-1');
      expect(payload.type, 'staff.created');
      expect(payload.workspaceId, isNull);
      expect(payload.entityId, 's-1');

      final decoded = PushPayload.tryParseJson(payload.toJsonString());
      expect(decoded, isNotNull);
      expect(decoded!.notificationId, 'n-1');
      expect(decoded.type, 'staff.created');
      expect(decoded.workspaceId, isNull);
      expect(decoded.entityId, 's-1');
      expect(PushPayload.tryParseJson('not-json'), isNull);
    });

    test('chat.mention mở đúng cuộc trò chuyện', () async {
      final target = await notificationRoutes['chat.mention']!(
        const NotificationModel(
          id: 'n-1',
          type: 'chat.mention',
          title: '',
          body: '',
          entityId: 'c-1',
          workspace: NotificationWorkspaceModel(id: 'ws-1', name: '', code: ''),
        ),
      );
      expect(target!.location, AppRoutes.conversation);
      expect(target.extra, {'workspaceId': 'ws-1', 'conversationId': 'c-1'});
    });

    test('push tin nhắn của người thuê không kèm workspace', () async {
      final target = await notificationRoutes['chat.message']!(
        const NotificationModel(
          id: '',
          type: 'chat.message',
          title: '',
          body: '',
          entityId: 'c-1',
        ),
      );
      expect(target!.extra, {'conversationId': 'c-1'});
    });

    test('chat nội bộ mở màn nội bộ, không đòi quyền chat', () async {
      for (final type in ['chat.internal', 'chat.internalMention']) {
        final target = await notificationRoutes[type]!(
          NotificationModel(
            id: '',
            type: type,
            title: '',
            body: '',
            entityId: 'c-1',
            workspace: const NotificationWorkspaceModel(
              id: 'ws-1',
              name: '',
              code: '',
            ),
          ),
        );
        expect(target!.location, AppRoutes.internalConversation);
        expect(target.extra, {'conversationId': 'c-1'});
      }
    });

    testWidgets(
      'D15: mở push có type lạ → đánh dấu đã đọc và mở màn danh sách thông báo',
      (tester) async {
        final repo = _FakeNotificationRepository(unreadCount: 2);
        final badgeCubit = NotificationBadgeCubit(repository: repo);
        addTearDown(badgeCubit.close);
        await badgeCubit.load();

        final router = GoRouter(
          initialLocation: '/start',
          routes: [
            GoRoute(
              path: '/start',
              builder: (context, _) => Scaffold(
                body: ElevatedButton(
                  onPressed: () {
                    NotificationNavigator.openFromPush(
                      context,
                      const PushPayload(
                        notificationId: 'n-unknown',
                        type: 'future.module.event',
                      ),
                      repository: repo,
                    );
                  },
                  child: const Text('TapPush'),
                ),
              ),
            ),
            GoRoute(
              path: AppRoutes.notifications,
              builder: (_, _) =>
                  const Scaffold(body: Text('NotificationsDestination')),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          BlocProvider<NotificationBadgeCubit>.value(
            value: badgeCubit,
            child: MaterialApp.router(
              locale: const Locale('vi'),
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('TapPush'));
        await tester.pumpAndSettle();

        expect(find.text('NotificationsDestination'), findsOneWidget);
        expect(repo.markedRead, ['n-unknown']);
        expect(badgeCubit.state, 1);
      },
    );
  });
}
