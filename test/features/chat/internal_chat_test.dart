import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_client.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/permission/permission_cubit.dart';
import 'package:roomee/core/permission/permission_keys.dart';
import 'package:roomee/core/permission/workspace_permission.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_banner.dart';
import 'package:roomee/core/widgets/app_segmented_select.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/chat/data/internal_chat_repository.dart';
import 'package:roomee/features/chat/presentation/bloc/chat_badge_cubit.dart';
import 'package:roomee/features/chat/presentation/bloc/conversation_bloc.dart';
import 'package:roomee/features/chat/presentation/bloc/internal_chat_cubit.dart';
import 'package:roomee/features/chat/presentation/screens/chat_home_screen.dart';
import 'package:roomee/features/chat/presentation/screens/conversation_screen.dart';
import 'package:roomee/features/chat/presentation/screens/internal_chat_list_screen.dart';
import 'package:roomee/features/chat/presentation/widgets/chat_composer.dart';

class _FakeRealtime implements IRealtimeClient {
  final _events = StreamController<RealtimeEvent>.broadcast();

  void emit(String entity) => _events.add(
    RealtimeEvent(entity: entity, action: RealtimeAction.updated),
  );

  @override
  Stream<RealtimeEvent> on(String entity) =>
      _events.stream.where((e) => e.entity == entity);

  @override
  Stream<void> get onResync => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _workspace = ChatWorkspaceModel(id: 'ws-1', name: 'Nhà trọ A');
const _me = InternalUserModel(userId: 'u-lan', name: 'Lan');
const _owner = InternalUserModel(userId: 'u-toan', name: 'Toàn', isOwner: true);

ChatMessageModel _message(
  int seq,
  String content, {
  String senderId = 'u-toan',
  String senderName = 'Toàn',
  ChatSenderRole role = ChatSenderRole.landlord,
  String? clientId,
}) => ChatMessageModel(
  id: 'm-$seq',
  seq: seq,
  conversationId: 'c-1',
  senderRole: role,
  senderId: senderId,
  senderName: senderName,
  content: content,
  clientId: clientId,
  createdAt: DateTime.now(),
);

class _FakeRepository implements IInternalChatRepository {
  List<InternalChatWorkspaceModel> workspaces = const [];
  InternalConversationModel conversation = const InternalConversationModel(
    id: 'c-1',
    isGroup: true,
    workspace: _workspace,
    members: [_owner, _me],
    canSend: true,
  );
  List<ChatMessageModel> messages = [];
  final List<String> opened = [];
  Object? conversationError;
  int listCalls = 0;
  ChatBadgeCount badge = (total: 0, internal: 0);

  @override
  Future<ChatBadgeCount> getBadge() async => badge;

  @override
  Stream<void> get onLocalChange => const Stream.empty();

  @override
  Future<List<InternalChatWorkspaceModel>> getInternalWorkspaces() async {
    listCalls++;
    return workspaces;
  }

  @override
  Future<InternalConversationModel> getInternalConversation(String id) async {
    if (conversationError != null) throw conversationError!;
    return conversation;
  }

  @override
  Future<InternalConversationModel> openInternal(
    String workspaceId, {
    String? userId,
  }) async {
    opened.add('$workspaceId ${userId ?? 'group'}');
    return conversation;
  }

  @override
  Future<List<ChatMessageModel>> getMessages(
    String conversationId, {
    String? workspaceId,
    int? before,
    required int limit,
  }) async => messages.reversed.toList();

  @override
  Future<List<ChatMessageModel>> getPins(
    String conversationId, {
    String? workspaceId,
  }) async => const [];

  @override
  Future<List<ChatMentionModel>> getMentionables(
    String? workspaceId,
    String id,
  ) async => const [];

  List<ChatReadModel> readReceipts = const [];

  @override
  Future<List<ChatReadModel>> getReads(
    String conversationId, {
    String? workspaceId,
  }) async => readReceipts;

  @override
  Future<void> sendTyping(String conversationId, {String? workspaceId}) async {}

  @override
  Future<void> markRead(
    String conversationId,
    int seq, {
    String? workspaceId,
  }) async {}

  @override
  Future<SendMessageResult> sendMessage(
    String conversationId, {
    required String content,
    required String clientId,
    List<String> imagePaths = const [],
    String? replyToId,
    String? listingId,
    String? workspaceId,
    bool isInternal = false,
  }) async => SendMessageResult(
    conversationId: conversationId,
    messages: [
      _message(
        99,
        content,
        senderId: 'u-lan',
        senderName: 'Lan',
        role: ChatSenderRole.staff,
        clientId: clientId,
      ),
    ],
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Ghi lại request và trả về dữ liệu rỗng hợp lệ.
class _RecordingAdapter implements HttpClientAdapter {
  final List<String> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add('${options.method} ${options.path}');
    final isList = [
      '/internal',
      '/messages',
      '/pins',
      '/mentionables',
      '/reads',
    ].any(options.path.endsWith) && options.method == 'GET';
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'data': isList ? [] : {'id': 'c-9'}}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(AppLocalizations.preload);

  late PermissionCubit permissions;
  setUp(() => permissions = PermissionCubit());
  tearDown(() => permissions.close());

  Future<void> pump(WidgetTester tester, Widget home) async {
    final authBloc = AuthBloc()
      ..emit(
        const Authenticated(
          user: UserModel(id: 'u-lan', email: 'lan@roomee.vn'),
          token: 't',
        ),
      );
    addTearDown(authBloc.close);
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: authBloc),
          BlocProvider<PermissionCubit>.value(value: permissions),
        ],
        child: MaterialApp.router(
          locale: const Locale('vi'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: GoRouter(
            routes: [
              GoRoute(path: '/', builder: (_, _) => home),
              GoRoute(
                path: AppRoutes.internalConversation,
                builder: (_, state) => Text('mở ${state.extra}'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test('đọc dữ liệu và gọi đúng đường dẫn API', () async {
    final item = InternalChatWorkspaceModel.fromJson({
      'workspace': {'id': 'ws-1', 'name': 'A'},
      'group': {'conversationId': null, 'lastMessage': null, 'unreadCount': 0},
      'people': [
        {
          'userId': 'u-1',
          'name': 'Hoa',
          'isOwner': false,
          'roleName': 'Bảo vệ',
          'isTemporary': false,
          'state': 'on_leave',
          'conversationId': 'c-1',
          'lastMessage': null,
          'unreadCount': 2,
        },
      ],
    });
    expect(item.people.single.user.state, InternalUserState.onLeave);
    expect(item.people.single.thread.conversationId, 'c-1');
    expect(item.people.single.thread.unreadCount, 2);

    final adapter = _RecordingAdapter();
    final client = ApiClient(dio: Dio()..httpClientAdapter = adapter);
    final repo = InternalChatRepository(
      remoteDataSource: InternalChatRemoteDataSource(client: client),
    );
    await repo.getInternalWorkspaces();
    await repo.openInternal('w');
    await repo.openInternal('w', userId: 'u');
    await repo.getInternalConversation('c');
    await repo.getMessages('c', limit: 30);
    await repo.sendMessage('c', content: 'x', clientId: 'k');
    await repo.markRead('c', 1);
    await repo.getPins('c');
    await repo.getMentionables(null, 'c');
    await repo.getReads('c');
    await repo.sendTyping('c');
    expect(adapter.requests, [
      'GET /chat/internal',
      'PUT /chat/internal/workspaces/w/group',
      'PUT /chat/internal/workspaces/w/direct/u',
      'GET /chat/internal/conversations/c',
      'GET /chat/internal/conversations/c/messages',
      'POST /chat/internal/conversations/c/messages',
      'POST /chat/internal/conversations/c/read',
      'GET /chat/internal/conversations/c/pins',
      'GET /chat/internal/conversations/c/mentionables',
      'GET /chat/internal/conversations/c/reads',
      'POST /chat/internal/conversations/c/typing',
    ]);
  });

  test('danh sách tải lại khi có tin mới, nhân sự hoặc vai trò đổi', () async {
    final realtime = _FakeRealtime();
    final repo = _FakeRepository();
    final cubit = InternalChatCubit(
      repository: repo,
      realtimeClient: realtime,
      coalescerWindow: Duration.zero,
    );
    addTearDown(cubit.close);
    await cubit.load();
    var calls = repo.listCalls;
    for (final entity in [
      RealtimeEntity.internalConversation,
      RealtimeEntity.staff,
      RealtimeEntity.role,
      RealtimeEntity.permission,
    ]) {
      realtime.emit(entity);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(repo.listCalls, ++calls, reason: entity);
    }
    realtime.emit(RealtimeEntity.conversation);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(repo.listCalls, calls);
  });

  group('Danh sách', () {
    late _FakeRepository repo;

    setUp(() {
      repo = _FakeRepository()
        ..workspaces = [
          InternalChatWorkspaceModel(
            workspace: _workspace,
            group: InternalThreadModel(
              conversationId: 'g-1',
              lastMessage: _message(5, 'Họp lúc 9h'),
              unreadCount: 1,
            ),
            people: const [
              (user: _owner, thread: InternalThreadModel()),
              (
                user: InternalUserModel(
                  userId: 'u-minh',
                  name: 'Minh',
                  roleName: 'Kế toán',
                ),
                thread: InternalThreadModel(),
              ),
              (
                user: InternalUserModel(
                  userId: 'u-tuan',
                  name: 'Tuấn',
                  isTemporary: true,
                ),
                thread: InternalThreadModel(),
              ),
              (
                user: InternalUserModel(
                  userId: 'u-hoa',
                  name: 'Hoa',
                  state: InternalUserState.onLeave,
                ),
                thread: InternalThreadModel(),
              ),
              (
                user: InternalUserModel(
                  userId: 'u-nam',
                  name: 'Nam',
                  state: InternalUserState.left,
                ),
                thread: InternalThreadModel(conversationId: 'd-nam'),
              ),
            ],
          ),
        ];
    });

    Future<void> pumpList(WidgetTester tester) =>
        pump(tester, Scaffold(body: InternalChatListScreen(repository: repo)));

    testWidgets('hiện đủ người kèm nhãn, một khu trọ thì ẩn tên', (
      tester,
    ) async {
      await pumpList(tester);
      expect(find.text(t('chatInternalGroup')), findsOneWidget);
      expect(find.text('Toàn: Họp lúc 9h'), findsOneWidget);
      for (final text in [
        'Toàn',
        'Minh · Kế toán',
        'Tuấn',
        'Hoa',
        'Nam',
        t('chatOwnerBadge'),
        t('chatInternalTemporary'),
        t('chatInternalOnLeave'),
        t('chatInternalLeft'),
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text(t('chatWorkspaceNoMessage')), findsNWidgets(5));
      expect(find.text('Nhà trọ A'), findsNothing);
      // Danh sách nội bộ không ghim được cuộc trò chuyện.
      await tester.longPress(find.text('Minh · Kế toán'));
      await tester.pumpAndSettle();
      expect(find.text(t('chatPinConversation')), findsNothing);
    });

    testWidgets('tải lại mỗi khi mục được hiện lại', (tester) async {
      final index = ValueNotifier(0);
      addTearDown(index.dispose);
      await pump(
        tester,
        Scaffold(
          body: ValueListenableBuilder(
            valueListenable: index,
            builder: (_, value, _) => IndexedStack(
              index: value,
              children: [
                const SizedBox(),
                InternalChatListScreen(repository: repo),
              ],
            ),
          ),
        ),
      );
      expect(repo.listCalls, 0);
      for (final (value, calls) in [(1, 1), (0, 1), (1, 2)]) {
        index.value = value;
        await tester.pumpAndSettle();
        expect(repo.listCalls, calls);
      }
    });

    testWidgets('nhiều khu trọ: header expand kèm số nhân sự, mặc định thu gọn', (
      tester,
    ) async {
      repo.workspaces = [
        ...repo.workspaces,
        const InternalChatWorkspaceModel(
          workspace: ChatWorkspaceModel(id: 'ws-2', name: 'Nhà trọ B'),
        ),
      ];
      await pumpList(tester);
      expect(find.text('Nhà trọ A'), findsOneWidget);
      expect(
        find.text(t('chatInternalMemberCount', {'count': '5'})),
        findsOneWidget,
      );
      // Mặc định thu gọn nên chưa thấy nội dung của khu trọ nào.
      expect(find.text(t('chatInternalGroup')), findsNothing);
      expect(find.text('Minh · Kế toán'), findsNothing);

      await tester.tap(find.text('Nhà trọ A'));
      await tester.pumpAndSettle();
      expect(find.text(t('chatInternalGroup')), findsOneWidget);
      expect(find.text('Minh · Kế toán'), findsOneWidget);

      await tester.tap(find.text('Nhà trọ A'));
      await tester.pumpAndSettle();
      expect(find.text(t('chatInternalGroup')), findsNothing);
      expect(find.text('Minh · Kế toán'), findsNothing);

      await tester.scrollUntilVisible(
        find.text('Nhà trọ B'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Nhà trọ B'), findsOneWidget);
    });

    testWidgets('nhiều khu trọ: badge chưa đọc nằm ở header', (tester) async {
      repo.workspaces = [
        ...repo.workspaces,
        const InternalChatWorkspaceModel(
          workspace: ChatWorkspaceModel(id: 'ws-2', name: 'Nhà trọ B'),
        ),
      ];
      await pumpList(tester);
      expect(find.text('1'), findsOneWidget);

      await tester.tap(find.text('Nhà trọ A'));
      await tester.pumpAndSettle();
      expect(find.text('1'), findsOneWidget, reason: 'badge vẫn ở header');
      expect(find.text('Minh · Kế toán'), findsOneWidget);
    });

    testWidgets('nhiều khu trọ: nhớ trạng thái expand khi tải lại', (
      tester,
    ) async {
      repo.workspaces = [
        ...repo.workspaces,
        const InternalChatWorkspaceModel(
          workspace: ChatWorkspaceModel(id: 'ws-2', name: 'Nhà trọ B'),
        ),
      ];
      await pumpList(tester);
      await tester.tap(find.text('Nhà trọ A'));
      await tester.pumpAndSettle();
      expect(find.text('Minh · Kế toán'), findsOneWidget);
      final calls = repo.listCalls;

      // Kéo để làm mới (dữ liệu mới về, vd. có tin mới) không làm thu gọn khu đang mở.
      await tester.fling(
        find.byType(Scrollable).last,
        const Offset(0, 300),
        1000,
      );
      await tester.pumpAndSettle();
      expect(repo.listCalls, greaterThan(calls));
      expect(find.text('Minh · Kế toán'), findsOneWidget);
    });

    testWidgets('nhiều khu trọ: tìm kiếm thì xổ phẳng, bỏ header expand', (
      tester,
    ) async {
      repo.workspaces = [
        ...repo.workspaces,
        const InternalChatWorkspaceModel(
          workspace: ChatWorkspaceModel(id: 'ws-2', name: 'Nhà trọ B'),
        ),
      ];
      await pumpList(tester);
      await tester.enterText(find.byType(TextField), 'tuan');
      await tester.pumpAndSettle();
      expect(find.text('Tuấn'), findsOneWidget);
      expect(find.text('Nhà trọ A'), findsOneWidget);
    });

    testWidgets('tìm theo tên, không cần dấu', (tester) async {
      await pumpList(tester);
      await tester.enterText(find.byType(TextField), 'tuan');
      await tester.pumpAndSettle();
      expect(find.text('Tuấn'), findsOneWidget);
      expect(find.text('Minh · Kế toán'), findsNothing);
      expect(find.text(t('chatInternalGroup')), findsNothing);

      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text(t('chatInternalSearchEmpty')), findsOneWidget);
    });

    testWidgets('chưa nhắn lần nào thì tạo cuộc trò chuyện rồi mở', (
      tester,
    ) async {
      await pumpList(tester);
      await tester.tap(find.text('Minh · Kế toán'));
      await tester.pumpAndSettle();
      expect(repo.opened, ['ws-1 u-minh']);
      expect(find.text('mở {conversationId: c-1}'), findsOneWidget);
    });

    testWidgets('đã có cuộc trò chuyện thì mở thẳng, kể cả người đã nghỉ', (
      tester,
    ) async {
      await pumpList(tester);
      await tester.tap(find.text('Nam'));
      await tester.pumpAndSettle();
      expect(repo.opened, isEmpty);
      expect(find.text('mở {conversationId: d-nam}'), findsOneWidget);
    });

    testWidgets('người tạm nghỉ chưa từng nhắn thì báo, không tạo', (
      tester,
    ) async {
      await pumpList(tester);
      await tester.tap(find.text('Hoa'));
      await tester.pump();
      expect(repo.opened, isEmpty);
      expect(
        find.text(t('chatInternalReadOnly', {'name': 'Hoa'})),
        findsOneWidget,
      );
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });
  });

  group('Màn chat', () {
    late _FakeRepository repo;
    late _FakeRealtime realtime;

    setUp(() {
      repo = _FakeRepository()
        ..messages = [
          _message(1, 'Chào cả nhà'),
          _message(
            2,
            'Dạ em chào anh',
            senderId: 'u-lan',
            senderName: 'Lan',
            role: ChatSenderRole.staff,
          ),
        ];
      realtime = _FakeRealtime();
    });

    Future<void> pumpChat(WidgetTester tester) => pump(
      tester,
      BlocProvider(
        create: (_) => ConversationBloc(
          conversationId: 'c-1',
          internalRepository: repo,
          realtimeClient: realtime,
        ),
        child: const ConversationScreen(),
      ),
    );

    void useDirect({bool canSend = true}) =>
        repo.conversation = InternalConversationModel(
          id: 'c-1',
          isGroup: false,
          workspace: _workspace,
          members: const [_owner, _me],
          canSend: canSend,
        );

    testWidgets('nhóm chung: tên thật người gửi, gửi tin được', (tester) async {
      await pumpChat(tester);
      expect(find.text(t('chatInternalGroup')), findsOneWidget);
      expect(find.text('Nhà trọ A'), findsOneWidget);
      expect(find.text('Toàn'), findsOneWidget);
      expect(find.text(t('chatOwnerBadge')), findsOneWidget);
      // Tin của mình không kèm tên, và không có công cụ của chat khách thuê.
      expect(find.textContaining('Lan'), findsNothing);
      expect(find.text(t('chatNote')), findsNothing);
      expect(find.byIcon(Icons.group_outlined), findsNothing);

      await tester.enterText(find.byType(TextField), 'Em nhận việc');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();
      expect(find.text('Em nhận việc'), findsOneWidget);
    });

    testWidgets('đã xem: nhóm chung hiện tên người đã đọc', (tester) async {
      repo.readReceipts = const [
        ChatReadModel(userId: 'u-toan', name: 'Toàn', seq: 2),
        ChatReadModel(userId: 'u-tuan', name: 'Tuấn', seq: 5),
        ChatReadModel(userId: 'u-hoa', name: 'Hoa', seq: 1),
        ChatReadModel(userId: 'u-lan', name: 'Lan', seq: 5),
      ];
      await pumpChat(tester);
      expect(
        find.textContaining(t('chatSeenBy', {'names': 'Toàn, Tuấn'})),
        findsOneWidget,
      );
    });

    testWidgets('đã xem: đông người thì rút gọn', (tester) async {
      repo.readReceipts = [
        for (final name in ['Toàn', 'Tuấn', 'Hoa', 'Minh'])
          ChatReadModel(userId: 'u-$name', name: name, seq: 2),
      ];
      await pumpChat(tester);
      expect(
        find.textContaining(
          t('chatSeenByMany', {'name': 'Toàn', 'count': '3'}),
        ),
        findsOneWidget,
      );
    });

    testWidgets('1-1: tên người kia trên đầu, không lặp ở từng tin', (
      tester,
    ) async {
      useDirect();
      repo.readReceipts = const [
        ChatReadModel(userId: 'u-toan', name: 'Toàn', seq: 2),
      ];
      await pumpChat(tester);
      expect(find.text('Toàn'), findsOneWidget);
      expect(find.text('${t('chatOwnerBadge')} · Nhà trọ A'), findsOneWidget);
      expect(find.textContaining(t('chatSeen')), findsOneWidget);
      expect(find.byType(ChatComposer), findsOneWidget);
    });

    testWidgets('người kia tạm nghỉ thì chỉ đọc ngay qua realtime', (
      tester,
    ) async {
      useDirect();
      await pumpChat(tester);
      useDirect(canSend: false);
      realtime.emit(RealtimeEntity.staff);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.byType(ChatComposer), findsNothing);
      expect(find.byType(AppBanner), findsOneWidget);
      expect(find.text('Chào cả nhà'), findsOneWidget);
    });

    testWidgets('mình mất quyền vào khu trọ thì ẩn nội dung', (tester) async {
      await pumpChat(tester);
      repo.conversationError = const NotFoundException();
      realtime.emit(RealtimeEntity.permission);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Chào cả nhà'), findsNothing);
      expect(find.byType(ChatComposer), findsNothing);
    });
  });

  testWidgets('hai mục hiện số chưa đọc riêng, đổi theo tin nội bộ mới', (
    tester,
  ) async {
    final repo = _FakeRepository()..badge = (total: 5, internal: 2);
    final realtime = _FakeRealtime();
    final cubit = ChatBadgeCubit(repository: repo, realtimeClient: realtime);
    addTearDown(cubit.close);
    await cubit.load();
    await pump(
      tester,
      BlocProvider.value(
        value: cubit,
        child: const Scaffold(body: ChatHomeScreen()),
      ),
    );
    expect(find.text('3'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);

    repo.badge = (total: 7, internal: 4);
    realtime.emit(RealtimeEntity.internalConversation);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('4'), findsOneWidget);
  });

  testWidgets('tab mở sẵn mục Nội bộ khi không xem được tin của khách', (
    tester,
  ) async {
    void allow(Set<String> keys) => permissions.emit(
      PermissionState.fromList([
        WorkspacePermission(
          workspaceId: 'ws-1',
          isOwner: false,
          permissions: keys,
        ),
      ]),
    );
    bool isInternal() => tester
        .widget<AppSegmentedSelect<bool>>(find.byType(AppSegmentedSelect<bool>))
        .selected!;

    allow({Perm.chatView});
    await pump(tester, const Scaffold(body: ChatHomeScreen()));
    expect(isInternal(), isFalse);
    allow({});
    await tester.pumpAndSettle();
    expect(isInternal(), isTrue);
    await tester.tap(find.text(t('chatTabTenants')));
    await tester.pumpAndSettle();
    expect(isInternal(), isFalse);
  });
}
