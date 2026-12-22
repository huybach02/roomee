import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_banner.dart';
import 'package:roomee/features/chat/data/chat_repository.dart';
import 'package:roomee/features/chat/data/models/chat_message_model.dart';
import 'package:roomee/features/chat/data/models/conversation_model.dart';
import 'package:roomee/features/chat/presentation/bloc/conversation_bloc.dart';
import 'package:roomee/features/chat/presentation/bloc/tenant_conversation_list_bloc.dart';
import 'package:roomee/features/chat/presentation/screens/conversation_screen.dart';
import 'package:roomee/features/chat/presentation/screens/tenant_conversation_list_screen.dart';
import 'package:roomee/features/chat/presentation/widgets/chat_composer.dart';
import 'package:roomee/features/chat/presentation/widgets/listing_card_bubble.dart';
import 'package:roomee/features/home/data/home_listing_repository.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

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

  void emitMessage(Map<String, dynamic> data) => _events.add(
    RealtimeEvent(
      entity: RealtimeEntity.chatMessage,
      action: RealtimeAction.created,
      id: data['id'] as String,
      data: data,
    ),
  );

  void emitConversation(String id) => _events.add(
    RealtimeEvent(
      entity: RealtimeEntity.conversation,
      action: RealtimeAction.updated,
      id: id,
    ),
  );

  void resync() => _resyncs.add(null);

  @override
  void dispose() {
    _events.close();
    _resyncs.close();
  }
}

const _workspace = ChatWorkspaceModel(id: 'ws-1', name: 'Nhà trọ A');
const _card = ListingCardModel(
  listingId: 'l-1',
  title: 'Phòng 101',
  rentPrice: 2500000,
  area: 25,
);

ChatMessageModel _message(
  int seq, {
  String? content,
  ChatSenderRole role = ChatSenderRole.staff,
  String? clientId,
}) => ChatMessageModel(
  id: 'm-$seq',
  seq: seq,
  conversationId: 'c-1',
  senderRole: role,
  senderName: 'Lan',
  content: content ?? 'Tin $seq',
  clientId: clientId,
  createdAt: DateTime.now(),
);

typedef _Sent = ({
  String? conversationId,
  String? listingId,
  String content,
  String clientId,
});

/// Server giả: gửi lại cùng `clientId` trả về đúng tin đã lưu.
class _FakeChatRepository implements IChatRepository {
  final _localChanges = StreamController<void>.broadcast();
  final List<ChatMessageModel> stored;
  bool hasConversation;
  bool attachListing = true;
  ChatWorkspaceModel workspace = _workspace;
  int unreadCount = 0;

  /// Lỗi trả về trước khi tin được lưu.
  Object? sendError;

  /// Lỗi trả về sau khi tin đã được lưu (mất phản hồi).
  Object? responseError;
  Completer<void>? sendGate;
  final List<_Sent> sent = [];
  final List<int> reads = [];
  int listCalls = 0;

  _FakeChatRepository({
    List<ChatMessageModel>? stored,
    this.hasConversation = true,
  }) : stored = stored ?? [];

  TenantConversationModel get conversation => TenantConversationModel(
    id: 'c-1',
    workspace: workspace,
    lastMessage: stored.lastOrNull,
    unreadCount: unreadCount,
  );

  void notifyLocalChange() => _localChanges.add(null);

  @override
  Stream<void> get onLocalChange => _localChanges.stream;

  @override
  Future<PaginationModel<TenantConversationModel>> getConversations({
    Map<String, dynamic>? queryParameters,
  }) async {
    listCalls++;
    final data = hasConversation ? [conversation] : <TenantConversationModel>[];
    return PaginationModel(
      data: data,
      total: data.length,
      page: 1,
      limit: 20,
      totalPages: 1,
    );
  }

  @override
  Future<TenantConversationModel> getConversationById(String id) async =>
      conversation;

  @override
  Future<ListingChatContextModel> getListingContext(String listingId) async =>
      ListingChatContextModel(
        workspace: workspace,
        conversation: hasConversation ? conversation : null,
        listingCard: _card,
        attachListing: attachListing,
      );

  @override
  Future<List<ChatMessageModel>> getMessages(
    String conversationId, {
    int? before,
    required int limit,
  }) async => stored.reversed
      .where((m) => before == null || m.seq < before)
      .take(limit)
      .toList();

  Future<SendMessageResult> _send(_Sent request) async {
    sent.add(request);
    await sendGate?.future;
    if (sendError != null) throw sendError!;

    var message = stored
        .where((m) => m.clientId == request.clientId)
        .firstOrNull;
    if (message == null) {
      message = _message(
        (stored.lastOrNull?.seq ?? 0) + 1,
        content: request.content,
        role: ChatSenderRole.tenant,
        clientId: request.clientId,
      );
      stored.add(message);
      hasConversation = true;
    }
    if (responseError != null) throw responseError!;
    return SendMessageResult(conversationId: 'c-1', messages: [message]);
  }

  @override
  Future<SendMessageResult> sendMessage(
    String conversationId, {
    required String content,
    required String clientId,
    String? listingId,
  }) => _send((
    conversationId: conversationId,
    listingId: listingId,
    content: content,
    clientId: clientId,
  ));

  @override
  Future<SendMessageResult> sendFromListing(
    String listingId, {
    required String content,
    required String clientId,
  }) => _send((
    conversationId: null,
    listingId: listingId,
    content: content,
    clientId: clientId,
  ));

  @override
  Future<void> markRead(String conversationId, int seq) async {
    reads.add(seq);
  }
}

class _FakeListingRepository implements IHomeListingRepository {
  @override
  Future<ListingDetailModel> getFeedListingDetail(String id) async =>
      throw const NotFoundException();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 5));

Widget _app(Widget home) => MaterialApp.router(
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
        path: AppRoutes.conversation,
        builder: (_, state) => Text('mở ${state.extra}'),
      ),
    ],
  ),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(AppLocalizations.preload);

  test('generateUuid đúng định dạng v4 và không lặp', () {
    final ids = List.generate(100, (_) => FunctionHelper.generateUuid());
    final v4 = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    expect(ids.every(v4.hasMatch), isTrue);
    expect(ids.toSet(), hasLength(100));
  });

  group('ConversationBloc', () {
    late _FakeChatRepository repo;
    late _FakeRealtimeClient realtime;

    setUp(() => realtime = _FakeRealtimeClient());
    tearDown(() => realtime.dispose());

    Future<ConversationBloc> open({
      String? conversationId = 'c-1',
      String? listingId,
    }) async {
      final bloc = ConversationBloc(
        conversationId: conversationId,
        listingId: listingId,
        repository: repo,
        realtimeClient: realtime,
        readDelay: const Duration(milliseconds: 1),
      )..add(const ConversationLoadEvent());
      addTearDown(bloc.close);
      await _settle();
      return bloc;
    }

    List<int> seqs(ConversationBloc bloc) =>
        bloc.state.messages.map((m) => m.seq).toList();

    test('tải trang đầu rồi tải thêm bằng seq nhỏ nhất', () async {
      repo = _FakeChatRepository(stored: List.generate(45, (i) => _message(i + 1)));
      final bloc = await open();
      expect(seqs(bloc), hasLength(chatMessagesPageSize));
      expect(bloc.state.hasReachedMax, isFalse);

      bloc.add(const ConversationLoadMoreEvent());
      await _settle();
      expect(seqs(bloc), List.generate(45, (i) => 45 - i));
      expect(bloc.state.hasReachedMax, isTrue);
    });

    test('lần đầu nhắn từ tin đăng, lần sau dùng cuộc trò chuyện vừa tạo', () async {
      repo = _FakeChatRepository(hasConversation: false);
      final bloc = await open(conversationId: null, listingId: 'l-1');
      expect(bloc.state.status, ConversationStatus.loaded);
      expect(bloc.state.attachedListing?.listingId, 'l-1');

      bloc
        ..add(const ConversationSendEvent('Phòng còn không ạ?'))
        ..add(const ConversationSendEvent('Cho mình xem với'));
      await _settle();
      expect(repo.sent[0].conversationId, isNull);
      expect(repo.sent[0].listingId, 'l-1');
      expect(repo.sent[1].conversationId, 'c-1');
      expect(repo.sent[1].listingId, isNull);
      expect(bloc.state.attachedListing, isNull);
      expect(bloc.state.pending, isEmpty);
      expect(seqs(bloc), [2, 1]);
    });

    test('đã có cuộc trò chuyện thì gửi kèm thẻ, bỏ thẻ thì không kèm', () async {
      repo = _FakeChatRepository(stored: [_message(1)]);
      final withCard = await open(conversationId: null, listingId: 'l-1');
      withCard.add(const ConversationSendEvent('a'));
      await _settle();
      expect(repo.sent.last.conversationId, 'c-1');
      expect(repo.sent.last.listingId, 'l-1');

      final withoutCard = await open(conversationId: null, listingId: 'l-1');
      withoutCard
        ..add(const ConversationListingRemovedEvent())
        ..add(const ConversationSendEvent('b'));
      await _settle();
      expect(repo.sent.last.listingId, isNull);

      repo.attachListing = false;
      final sameListing = await open(conversationId: null, listingId: 'l-1');
      expect(sameListing.state.attachedListing, isNull);
    });

    test('mất mạng: gửi lại cùng clientId, giữ thẻ, không trùng', () async {
      repo = _FakeChatRepository(stored: [_message(1)])
        ..responseError = const TimeoutException();
      final bloc = await open(conversationId: null, listingId: 'l-1');
      bloc.add(const ConversationSendEvent('Chào'));
      await _settle();
      final failed = bloc.state.pending.single;
      expect(failed.isFailed, isTrue);
      expect(failed.listing?.listingId, 'l-1');

      repo.responseError = null;
      bloc.add(ConversationRetryEvent(failed.clientId));
      await _settle();
      expect(repo.sent.map((s) => s.clientId).toSet(), {failed.clientId});
      expect(repo.sent.last.listingId, 'l-1');
      expect(bloc.state.pending, isEmpty);
      expect(bloc.state.messages.where((m) => m.content == 'Chào'), hasLength(1));
    });

    test('409: bỏ thẻ và cập nhật trạng thái khu trọ', () async {
      repo = _FakeChatRepository(stored: [_message(1)])
        ..sendError = const ClientException(message: 'Ngưng', statusCode: 409);
      final bloc = await open(conversationId: null, listingId: 'l-1');
      repo.workspace = const ChatWorkspaceModel(
        id: 'ws-1',
        name: 'Nhà trọ A',
        isDeleted: true,
      );
      bloc.add(const ConversationSendEvent('Chào'));
      await _settle();
      expect(bloc.state.pending.single.error, 'Ngưng');
      expect(bloc.state.pending.single.listing, isNull);
      expect(bloc.state.workspace?.isDeleted, isTrue);
    });

    test('gửi lần lượt theo thứ tự bấm', () async {
      repo = _FakeChatRepository()..sendGate = Completer<void>();
      final bloc = await open();
      bloc
        ..add(const ConversationSendEvent('1'))
        ..add(const ConversationSendEvent('2'));
      await _settle();
      expect(repo.sent, hasLength(1));
      expect(bloc.state.pending, hasLength(2));

      repo.sendGate!.complete();
      await _settle();
      expect(repo.sent.map((s) => s.content), ['1', '2']);
      expect(bloc.state.pending, isEmpty);
    });

    test('realtime: chèn đúng vị trí, không trùng, bỏ qua cuộc khác', () async {
      repo = _FakeChatRepository(stored: [_message(1)]);
      final bloc = await open();
      Map<String, dynamic> json(int seq, [String conversationId = 'c-1']) => {
        'id': 'm-$seq',
        'seq': '$seq',
        'conversationId': conversationId,
        'type': 'text',
        'senderRole': 'staff',
        'sender': {'id': 'u-1', 'name': 'Lan'},
        'content': 'Tin $seq',
        'createdAt': '2026-12-22T03:00:00.000Z',
      };
      realtime
        ..emitMessage(json(3))
        ..emitMessage(json(2))
        ..emitMessage(json(3))
        ..emitMessage(json(9, 'c-2'));
      await _settle();
      expect(seqs(bloc), [3, 2, 1]);
      expect(bloc.state.messages.first.senderName, 'Lan');
    });

    test('nối lại: gộp tin lỡ; lỡ quá một trang thì tải lại từ đầu', () async {
      repo = _FakeChatRepository(stored: [_message(1)]);
      final bloc = await open();
      repo.stored.addAll([_message(2), _message(3)]);
      realtime.resync();
      await _settle();
      expect(seqs(bloc), [3, 2, 1]);

      repo.stored.addAll(List.generate(40, (i) => _message(i + 4)));
      realtime.resync();
      await _settle();
      expect(seqs(bloc), List.generate(30, (i) => 43 - i));

      bloc.add(const ConversationLoadMoreEvent());
      await _settle();
      expect(seqs(bloc), List.generate(43, (i) => 43 - i));
    });

    test('đã đọc: gộp nhiều lần, không gửi lại, gửi nốt khi đóng', () async {
      repo = _FakeChatRepository(stored: [_message(1)]);
      final bloc = await open();
      bloc
        ..add(const ConversationSeenEvent())
        ..add(const ConversationSeenEvent());
      await _settle();
      bloc.add(const ConversationSeenEvent());
      await _settle();
      expect(repo.reads, [1]);

      final slow = ConversationBloc(conversationId: 'c-1', repository: repo)
        ..add(const ConversationLoadEvent());
      await _settle();
      slow.add(const ConversationSeenEvent());
      await _settle();
      expect(repo.reads, [1]);
      await slow.close();
      expect(repo.reads, [1, 1]);
    });
  });

  test('danh sách tải lại khi có tin mới và khi chính máy này thao tác', () async {
    final repo = _FakeChatRepository(stored: [_message(1)]);
    final realtime = _FakeRealtimeClient();
    final bloc = TenantConversationListBloc(
      repository: repo,
      realtimeClient: realtime,
      coalescerWindow: const Duration(milliseconds: 1),
    )..add(const TenantConversationListLoadEvent());
    addTearDown(bloc.close);
    addTearDown(realtime.dispose);
    await _settle();
    int lastSeq() => (bloc.state as TenantConversationListLoaded)
        .conversations
        .single
        .lastMessage!
        .seq;
    expect(lastSeq(), 1);

    repo.stored.add(_message(2));
    realtime.emitConversation('ngoài-danh-sách');
    await _settle();
    expect(lastSeq(), 2);

    repo.stored.add(_message(3));
    repo.notifyLocalChange();
    await _settle();
    expect(lastSeq(), 3);
  });

  group('Màn hình', () {
    Future<void> pumpChat(
      WidgetTester tester,
      _FakeChatRepository repo, {
      String? conversationId = 'c-1',
      String? listingId,
    }) async {
      await tester.pumpWidget(
        _app(
          BlocProvider(
            create: (_) => ConversationBloc(
              conversationId: conversationId,
              listingId: listingId,
              repository: repo,
            ),
            child: ConversationScreen(
              listingRepository: _FakeListingRepository(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('gửi tin đầu tiên từ tin đăng', (tester) async {
      final repo = _FakeChatRepository(hasConversation: false);
      await pumpChat(tester, repo, conversationId: null, listingId: 'l-1');
      expect(find.text(t('chatStart', {'name': 'Nhà trọ A'})), findsOneWidget);
      expect(find.byType(ListingCardBubble), findsOneWidget);
      expect(find.text('2.500.000 đ · 25 m²'), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsNothing);

      final send = find.widgetWithIcon(IconButton, Icons.send_rounded);
      await tester.enterText(find.byType(TextField), '   ');
      await tester.pump();
      expect(tester.widget<IconButton>(send).onPressed, isNull);
      await tester.enterText(find.byType(TextField), 'a' * 2001);
      await tester.pump();
      expect(tester.widget<IconButton>(send).onPressed, isNull);

      await tester.enterText(find.byType(TextField), '  Còn phòng không?  ');
      await tester.pump();
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(repo.sent.single.content, 'Còn phòng không?');
      expect(find.text('Còn phòng không?'), findsOneWidget);
      expect(find.text(t('chatStart', {'name': 'Nhà trọ A'})), findsNothing);
    });

    testWidgets('tên người gửi, tin hệ thống, thẻ tin đăng đã gỡ', (
      tester,
    ) async {
      final repo = _FakeChatRepository(
        stored: [
          const ChatMessageModel(
            id: 'm-1',
            seq: 1,
            conversationId: 'c-1',
            type: ChatMessageType.listing,
            senderRole: ChatSenderRole.tenant,
            listing: _card,
          ),
          const ChatMessageModel(
            id: 'm-2',
            seq: 2,
            conversationId: 'c-1',
            type: ChatMessageType.system,
            senderRole: ChatSenderRole.system,
            systemEvent: ChatSystemEvent.joined,
            systemTargetName: 'Lan',
          ),
          _message(3),
          _message(4, role: ChatSenderRole.landlord),
        ],
      );
      await pumpChat(tester, repo);
      expect(find.text('Lan · Nhà trọ A đã tham gia hỗ trợ'), findsOneWidget);
      expect(find.text('Lan · Nhà trọ A'), findsOneWidget);
      expect(find.text(t('chatOwnerBadge')), findsOneWidget);

      await tester.pump(const Duration(seconds: 1));
      expect(repo.reads, [4]);

      await tester.tap(find.byType(ListingCardBubble));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(t('chatListingUnavailable')), findsOneWidget);
    });

    testWidgets('gửi lỗi rồi chạm để gửi lại', (tester) async {
      final repo = _FakeChatRepository(stored: [_message(1)])
        ..sendError = const NoInternetException();
      await pumpChat(tester, repo);
      await tester.enterText(find.byType(TextField), 'Alo');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();
      expect(find.textContaining(t('chatRetry')), findsOneWidget);

      repo.sendError = null;
      await tester.tap(find.text('Alo'));
      await tester.pumpAndSettle();
      expect(find.textContaining(t('chatRetry')), findsNothing);
      expect(find.text('Alo'), findsOneWidget);
    });

    testWidgets('khu trọ đã xoá: hiện banner, ẩn ô nhập', (tester) async {
      final repo = _FakeChatRepository(stored: [_message(1)])
        ..workspace = const ChatWorkspaceModel(
          id: 'ws-1',
          name: 'Nhà trọ A',
          isDeleted: true,
        );
      await pumpChat(tester, repo);
      expect(find.byType(AppBanner), findsOneWidget);
      expect(find.text(t('chatWorkspaceInactive')), findsOneWidget);
      expect(find.byType(ChatComposer), findsNothing);
      expect(find.text('Tin 1'), findsOneWidget);
    });

    testWidgets('app ở nền thì chưa tính là đã đọc', (tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );
      final repo = _FakeChatRepository(stored: [_message(1)]);
      await pumpChat(tester, repo);
      await tester.pump(const Duration(seconds: 2));
      expect(repo.reads, isEmpty);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 2));
      expect(repo.reads, [1]);
    });

    testWidgets('danh sách: trống, xem trước, bấm để mở', (tester) async {
      final repo = _FakeChatRepository(hasConversation: false);
      await tester.pumpWidget(
        _app(Scaffold(body: TenantConversationListScreen(repository: repo))),
      );
      await tester.pumpAndSettle();
      expect(find.text(t('chatEmpty')), findsOneWidget);

      repo
        ..hasConversation = true
        ..unreadCount = 1
        ..stored.add(
          _message(1, content: 'Chào', role: ChatSenderRole.tenant),
        );
      await tester.fling(
        find.text(t('chatEmpty')),
        const Offset(0, 400),
        1000,
      );
      await tester.pumpAndSettle();
      expect(find.text('Nhà trọ A'), findsOneWidget);
      expect(find.text('Bạn: Chào'), findsOneWidget);

      await tester.tap(find.text('Nhà trọ A'));
      await tester.pumpAndSettle();
      expect(find.text('mở {conversationId: c-1}'), findsOneWidget);
    });
  });
}
