import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart' show ProgressCallback;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gal/gal.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/media/image_saver.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/permission/permission_cubit.dart';
import 'package:roomee/core/permission/permission_keys.dart';
import 'package:roomee/core/permission/workspace_permission.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_banner.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/chat/data/chat_repository.dart';
import 'package:roomee/features/chat/presentation/bloc/chat_badge_cubit.dart';
import 'package:roomee/features/chat/presentation/bloc/conversation_bloc.dart';
import 'package:roomee/features/chat/presentation/bloc/conversation_list_bloc.dart';
import 'package:roomee/features/chat/presentation/screens/chat_workspace_list_screen.dart';
import 'package:roomee/features/chat/presentation/screens/conversation_list_screen.dart';
import 'package:roomee/features/chat/presentation/screens/conversation_screen.dart';
import 'package:roomee/features/chat/presentation/screens/tenant_conversation_list_screen.dart';
import 'package:roomee/features/chat/presentation/widgets/chat_badge.dart';
import 'package:roomee/features/chat/presentation/widgets/chat_composer.dart';
import 'package:roomee/features/chat/presentation/widgets/listing_card_bubble.dart';
import 'package:roomee/features/chat/presentation/widgets/message_action_menu.dart';
import 'package:roomee/features/chat/presentation/widgets/message_bubble.dart';
import 'package:roomee/features/chat/presentation/widgets/pinned_messages.dart';
import 'package:roomee/features/chat/presentation/widgets/reply_quote.dart';
import 'package:roomee/features/chat/chat_formatter.dart';
import 'package:roomee/features/general/data/general_repository.dart';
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

  void emitChange(String action, String id, [Map<String, dynamic>? data]) =>
      _events.add(
        RealtimeEvent(
          entity: RealtimeEntity.chatMessage,
          action: action,
          id: id,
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

  void emitPresence(String entity, String id, Map<String, dynamic> data) =>
      _events.add(
        RealtimeEvent(
          entity: entity,
          action: RealtimeAction.updated,
          id: id,
          data: data,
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
  ChatMessageModel? replyTo,
  bool isInternal = false,
  bool isRecalled = false,
  DateTime? createdAt,
}) => ChatMessageModel(
  id: 'm-$seq',
  seq: seq,
  conversationId: 'c-1',
  senderRole: role,
  senderName: 'Lan',
  content: isRecalled ? null : content ?? 'Tin $seq',
  isRecalled: isRecalled,
  clientId: clientId,
  replyTo: replyTo,
  isInternal: isInternal,
  createdAt: createdAt ?? DateTime.now(),
);

ChatMessageModel _pinned(ChatMessageModel m, {bool isPinned = true}) =>
    ChatMessageModel(
      id: m.id,
      seq: m.seq,
      conversationId: m.conversationId,
      senderRole: m.senderRole,
      senderName: m.senderName,
      content: m.content,
      isInternal: m.isInternal,
      createdAt: m.createdAt,
      pinnedAt: isPinned ? DateTime(2026, 1, 1, 0, 0, m.seq) : null,
    );

typedef _Sent = ({
  String? conversationId,
  String? listingId,
  String content,
  String clientId,
  List<String> imagePaths,
  String? replyToId,
  bool isInternal,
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

  /// Trang tin đã đọc xong ở server, phản hồi còn đang trên đường.
  Completer<void>? fetchGate;
  final List<_Sent> sent = [];
  final List<int> reads = [];
  int listCalls = 0;
  final List<int> fetchLimits = [];

  _FakeChatRepository({
    List<ChatMessageModel>? stored,
    this.hasConversation = true,
  }) : stored = stored ?? [];

  TenantConversationModel get conversation => TenantConversationModel(
    id: 'c-1',
    workspace: workspace,
    lastMessage: stored.lastOrNull,
    unreadCount: unreadCount,
    isPinned: isConversationPinned,
  );

  bool isConversationPinned = false;

  @override
  Future<void> setConversationPinned(
    String conversationId, {
    required bool isPinned,
    String? workspaceId,
  }) async {
    actions.add(
      '${isPinned ? 'pin' : 'unpin'} $conversationId ${workspaceId ?? '-'}',
    );
    if (actionError != null) throw actionError!;
    isConversationPinned = isPinned;
    notifyLocalChange();
  }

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
    String? workspaceId,
    int? before,
    required int limit,
  }) async {
    fetchLimits.add(limit);
    final page = stored.reversed
        .where((m) => before == null || m.seq < before)
        .take(limit)
        .toList();
    await fetchGate?.future;
    return page;
  }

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
        isInternal: request.isInternal,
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
    List<String> imagePaths = const [],
    String? replyToId,
    String? listingId,
    String? workspaceId,
    bool isInternal = false,
  }) => _send((
    conversationId: conversationId,
    listingId: listingId,
    content: content,
    clientId: clientId,
    imagePaths: imagePaths,
    replyToId: replyToId,
    isInternal: isInternal,
  ));

  @override
  Future<SendMessageResult> sendFromListing(
    String listingId, {
    required String content,
    required String clientId,
    List<String> imagePaths = const [],
    String? replyToId,
  }) => _send((
    conversationId: null,
    listingId: listingId,
    content: content,
    clientId: clientId,
    imagePaths: imagePaths,
    replyToId: replyToId,
    isInternal: false,
  ));

  @override
  Future<ChatMessageModel> recallMessage(
    String conversationId,
    String messageId, {
    String? workspaceId,
  }) async {
    actions.add('recall $messageId');
    if (actionError != null) throw actionError!;
    final index = stored.indexWhere((m) => m.id == messageId);
    return stored[index] = _message(
      stored[index].seq,
      role: stored[index].senderRole,
      isRecalled: true,
    );
  }

  List<ChatMessageModel> pins = [];

  @override
  Future<List<ChatMessageModel>> getPins(
    String conversationId, {
    String? workspaceId,
  }) async => pins;

  @override
  Future<List<ChatMessageModel>> setPinned(
    String conversationId,
    String messageId, {
    required bool isPinned,
    String? workspaceId,
  }) async {
    actions.add('${isPinned ? 'pin' : 'unpin'} $messageId');
    if (actionError != null) throw actionError!;
    final message = _pinned(
      stored.firstWhere((m) => m.id == messageId),
      isPinned: isPinned,
    );
    stored[stored.indexWhere((m) => m.id == messageId)] = message;
    pins = stored.where((m) => m.pinnedAt != null).toList();
    final notice = ChatMessageModel(
      id: 'n-${stored.length}',
      seq: stored.last.seq + 1,
      conversationId: 'c-1',
      type: ChatMessageType.system,
      senderRole: ChatSenderRole.system,
      systemEvent: isPinned ? ChatSystemEvent.pinned : ChatSystemEvent.unpinned,
      systemTargetName: 'Hùng',
      systemTargetRole: ChatSenderRole.landlord,
      replyTo: message,
    );
    stored.add(notice);
    return [message, notice];
  }

  Object? reactError;

  @override
  Future<ChatMessageModel> react(
    String conversationId,
    String messageId,
    String? emoji, {
    String? workspaceId,
  }) async {
    actions.add('react $messageId $emoji');
    await sendGate?.future;
    if (reactError != null) throw reactError!;
    final index = stored.indexWhere((m) => m.id == messageId);
    final isTenant = workspaceId == null;
    return stored[index] = stored[index].copyWith(
      reactions: [
        for (final r in stored[index].reactions)
          if (r.isTenant != isTenant) r,
        if (emoji != null)
          ChatReactionModel(emoji: emoji, userId: 'u-me', isTenant: isTenant),
      ],
    );
  }

  @override
  Future<void> hideMessage(
    String conversationId,
    String messageId, {
    String? workspaceId,
  }) async {
    actions.add('hide $messageId');
    stored.removeWhere((m) => m.id == messageId);
  }

  @override
  Future<void> markRead(
    String conversationId,
    int seq, {
    String? workspaceId,
  }) async {
    reads.add(seq);
  }

  List<ChatReadModel> readReceipts = const [];
  int typingCalls = 0;

  @override
  Future<List<ChatReadModel>> getReads(
    String conversationId, {
    String? workspaceId,
  }) async => readReceipts;

  @override
  Future<void> sendTyping(String conversationId, {String? workspaceId}) async =>
      typingCalls++;

  // Phía khu trọ
  WorkspaceConversationDetailModel detail = const WorkspaceConversationDetailModel(
    workspace: _workspace,
    tenant: ChatTenantModel(id: 'u-toan', name: 'Toàn'),
  );
  List<ChatWorkspaceSummaryModel> summaries = const [];
  final List<Map<String, dynamic>?> queries = [];
  final List<String> actions = [];
  List<ChatMentionModel> mentionables = const [];
  Object? actionError;

  int badge = 0;

  @override
  Future<ChatBadgeCount> getBadge() async => (total: badge, internal: 0);

  @override
  Future<List<ChatWorkspaceSummaryModel>> getWorkspaceSummaries() async =>
      summaries;

  @override
  Future<PaginationModel<WorkspaceConversationModel>> getWorkspaceConversations(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  }) async {
    queries.add(queryParameters);
    final isAll = queryParameters?['filter'] == 'all';
    return PaginationModel(
      data: [
        WorkspaceConversationModel(
          id: isAll ? 'c-1' : 'c-2',
          workspaceId: workspaceId,
          tenant: ChatTenantModel(id: 'u', name: isAll ? 'Toàn' : 'Mai'),
          lastMessage: _message(1, content: 'Chào bạn'),
          awaitingReply: !isAll,
          isPinned: isConversationPinned,
        ),
      ],
      total: 1,
      page: 1,
      limit: 20,
      totalPages: 1,
    );
  }

  @override
  Future<WorkspaceConversationDetailModel> getWorkspaceConversationDetail(
    String workspaceId,
    String id,
  ) async => detail;

  void setMembers({
    bool isMember = false,
    bool canLeave = false,
    List<ConversationMemberModel> members = const [],
  }) => detail = WorkspaceConversationDetailModel(
    workspace: detail.workspace,
    tenant: detail.tenant,
    isMember: isMember,
    canLeave: canLeave,
    members: members,
  );

  @override
  Future<List<ChatMentionModel>> getMentionables(
    String? workspaceId,
    String id,
  ) async => mentionables;

  @override
  Future<void> join(String workspaceId, String id) async {
    actions.add('join');
    if (actionError != null) throw actionError!;
    setMembers(
      isMember: true,
      canLeave: true,
      members: const [ConversationMemberModel(userId: 'u-lan', name: 'Lan')],
    );
  }

  @override
  Future<void> leave(String workspaceId, String id) async {
    actions.add('leave');
    setMembers();
  }

  @override
  Future<void> removeMember(
    String workspaceId,
    String id,
    String userId,
  ) async {
    actions.add('remove $userId');
    setMembers();
  }
}

class _FakeUploadRepository implements IImageUploadRepository {
  Object? error;
  final List<(int, String?)> calls = [];

  @override
  Future<List<ImageModel>> uploadImages(
    List<File> files, {
    String? workspaceId,
    String? scope,
    ProgressCallback? onSendProgress,
  }) async {
    calls.add((files.length, scope));
    if (error != null) throw error!;
    return [
      for (final file in files) ImageModel(path: 'up/${file.path}', url: ''),
    ];
  }
}

class _FakeImageSaver implements ImageSaver {
  Object? error;
  final List<List<String>> saved = [];

  @override
  Future<void> saveAll(List<String> urls) async {
    if (error != null) throw error!;
    saved.add(urls);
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
      GoRoute(
        path: AppRoutes.chatWorkspaceConversations,
        builder: (_, state) => Text('lọc ${(state.extra as Map)['filter']}'),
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

    test('gửi ảnh: tải lên trước, gửi lại không tải lại ảnh đã lên', () async {
      repo = _FakeChatRepository();
      final uploads = _FakeUploadRepository()
        ..error = const NoInternetException();
      final bloc = ConversationBloc(
        conversationId: 'c-1',
        repository: repo,
        imageUploadRepository: uploads,
      )..add(const ConversationLoadEvent());
      addTearDown(bloc.close);
      await _settle();

      bloc.add(ConversationSendEvent('', images: [File('a'), File('b')]));
      await _settle();
      final clientId = bloc.state.pending.single.clientId;
      expect(bloc.state.pending.single.isFailed, isTrue);
      expect(repo.sent, isEmpty);

      uploads.error = null;
      repo.sendError = const NoInternetException();
      bloc.add(ConversationRetryEvent(clientId));
      await _settle();
      expect(bloc.state.pending.single.isFailed, isTrue);
      expect(bloc.state.pending.single.images, hasLength(2));

      repo.sendError = null;
      bloc.add(ConversationRetryEvent(clientId));
      await _settle();
      expect(uploads.calls, [(2, 'message'), (2, 'message')]);
      expect(repo.sent.map((s) => s.imagePaths), [
        ['up/a', 'up/b'],
        ['up/a', 'up/b'],
      ]);
      expect(bloc.state.pending, isEmpty);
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

    test('realtime: thu hồi và xoá không chèn tin chưa tải', () async {
      final quoted = _message(20);
      repo = _FakeChatRepository(
        stored: [
          ...List.generate(39, (i) => _message(i + 1)),
          _message(40, replyTo: quoted),
        ],
      );
      final bloc = await open();
      expect(seqs(bloc).last, 11);
      Map<String, dynamic> recalled(int seq) => {
        'id': 'm-$seq',
        'seq': '$seq',
        'conversationId': 'c-1',
        'type': 'text',
        'senderRole': 'staff',
        'isRecalled': true,
      };

      realtime.emitChange('updated', 'm-20', recalled(20));
      realtime.emitChange('updated', 'm-5', recalled(5));
      realtime.emitChange('deleted', 'm-39');
      await _settle();
      expect(seqs(bloc).last, 11);
      expect(seqs(bloc), isNot(contains(39)));
      final messages = bloc.state.messages;
      expect(messages.firstWhere((m) => m.seq == 20).isRecalled, isTrue);
      expect(messages.first.replyTo!.isRecalled, isTrue);
      expect(messages.first.replyTo!.content, isNull);
    });

    test('realtime: ghim tin chưa tải, thu hồi thì gỡ khỏi thanh ghim', () async {
      repo = _FakeChatRepository(
        stored: List.generate(40, (i) => _message(i + 1)),
      );
      final bloc = await open();
      Map<String, dynamic> change({String? pinnedAt, bool isRecalled = false}) => {
        'id': 'm-5',
        'seq': '5',
        'conversationId': 'c-1',
        'type': 'text',
        'senderRole': 'staff',
        'content': isRecalled ? null : 'Tin 5',
        'pinnedAt': pinnedAt,
        'isRecalled': isRecalled,
      };
      realtime.emitChange('updated', 'm-5', change(pinnedAt: '2026-12-24T00:00:00Z'));
      await _settle();
      expect(bloc.state.pins.single.id, 'm-5');
      expect(seqs(bloc).last, 11);

      realtime.emitChange('updated', 'm-5', change(isRecalled: true));
      await _settle();
      expect(bloc.state.pins, isEmpty);
    });

    test('tin gốc bị thu hồi khi tin trả lời đang gửi lỗi: gửi lại không kèm trích', () async {
      repo = _FakeChatRepository(stored: [_message(1)])
        ..sendError = const NoInternetException();
      final bloc = await open();
      bloc.add(ConversationSendEvent('Vâng', replyTo: _message(1)));
      await _settle();
      realtime.emitChange('updated', 'm-1', {
        'id': 'm-1',
        'seq': '1',
        'conversationId': 'c-1',
        'senderRole': 'staff',
        'isRecalled': true,
      });
      await _settle();
      repo.sendError = null;
      bloc.add(ConversationRetryEvent(bloc.state.pending.single.clientId));
      await _settle();
      expect(repo.sent.map((s) => s.replyToId), ['m-1', null]);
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

    test('nối lại: tin đến đúng lúc đang tải bù không che lỗ hổng, không bị mất', () async {
      // Tin 44 đã nằm trong trang vừa tải, hoặc đến sau khi server đọc trang đó.
      for (final inPage in [true, false]) {
        repo = _FakeChatRepository(stored: [_message(1), _message(2)]);
        final bloc = await open();
        repo.stored.addAll(List.generate(41, (i) => _message(i + 3)));
        if (inPage) repo.stored.add(_message(44));
        repo.fetchGate = Completer<void>();
        realtime.resync();
        await _settle();
        realtime.emitMessage({
          'id': 'm-44',
          'seq': '44',
          'conversationId': 'c-1',
          'type': 'text',
          'senderRole': 'staff',
          'content': 'Tin 44',
          'createdAt': '2026-12-22T03:00:00.000Z',
        });
        await _settle();
        repo.fetchGate!.complete();
        await _settle();
        if (!inPage) repo.stored.add(_message(44));
        expect(seqs(bloc).first, 44);

        bloc.add(const ConversationLoadMoreEvent());
        await _settle();
        expect(seqs(bloc), List.generate(44, (i) => 44 - i));
      }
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

  test('tin báo ghim: tên theo người xem, mất nội dung khi tin bị thu hồi', () {
    ChatMessageModel notice(String role, {bool isRecalled = false}) =>
        ChatMessageModel.fromJson({
          'id': 'n-1',
          'seq': '2',
          'conversationId': 'c-1',
          'type': 'system',
          'senderRole': 'system',
          'system': {'event': 'pinned', 'targetName': 'Lan', 'targetRole': role},
          'replyTo': {
            'id': 'm-1',
            'seq': '1',
            'type': 'text',
            'senderRole': 'staff',
            'content': isRecalled ? null : 'Cọc 1 triệu',
            'isRecalled': isRecalled,
          },
        });
    String pinned(String name) =>
        t('chatSystemPinnedContent', {'name': name, 'content': 'Cọc 1 triệu'});

    expect(ChatFormatter.systemText(notice('staff'), 'A'), pinned('Lan · A'));
    expect(ChatFormatter.systemText(notice('landlord'), 'A'), pinned('Lan'));
    expect(
      ChatFormatter.systemText(notice('tenant'), 'A'),
      pinned(t('chatYouName')),
    );
    expect(ChatFormatter.workspaceSystemText(notice('tenant')), pinned('Lan'));
    expect(
      ChatFormatter.workspaceSystemText(notice('staff', isRecalled: true)),
      t('chatSystemPinned', {'name': 'Lan'}),
    );
  });

  test('tin ảnh: đọc từ API và dòng xem trước', () {
    ChatMessageModel parse(String? content) => ChatMessageModel.fromJson({
      'id': 'm-1',
      'seq': '1',
      'conversationId': 'c-1',
      'type': 'image',
      'senderRole': 'tenant',
      'content': content,
      'images': [
        {'url': 'full', 'thumbnailUrl': 'thumb'},
      ],
    });

    final message = parse(null);
    expect(message.type, ChatMessageType.image);
    expect(message.images.single.thumbnailUrl, 'thumb');
    final sentImages = t('chatSentImages', {'count': '1'});
    expect(
      ChatFormatter.preview(message, 'A'),
      t('chatYou', {'content': sentImages}),
    );
    expect(ChatFormatter.workspacePreview(parse('Xem nhé'), null), 'Xem nhé');
  });

  test('danh sách tải lại khi có tin mới và khi chính máy này thao tác', () async {
    final repo = _FakeChatRepository(stored: [_message(1)]);
    final realtime = _FakeRealtimeClient();
    final bloc = ConversationListBloc<TenantConversationModel>(
      fetchPage: (query) => repo.getConversations(queryParameters: query),
      getId: (conversation) => conversation.id,
      onLocalChange: repo.onLocalChange,
      realtimeClient: realtime,
      coalescerWindow: const Duration(milliseconds: 1),
    )..add(const ConversationListLoadEvent());
    addTearDown(bloc.close);
    addTearDown(realtime.dispose);
    await _settle();
    int lastSeq() => (bloc.state as ConversationListLoaded<TenantConversationModel>)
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
      ImageSaver? saver,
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
              imageSaver: saver,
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
      expect(find.text(t('chatNote')), findsNothing);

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

    /// 400 tin, tin mới nhất trả lời tin số [target]; chạm khung trích rồi kiểm tra tin gốc hiện ra.
    Future<_FakeChatRepository> pumpQuote(WidgetTester tester, int target) async {
      final repo = _FakeChatRepository(
        stored: [
          for (var i = 1; i < 400; i++)
            _message(i, content: 'Tin $i${'\ndài' * (i % 4)}'),
          _message(400, content: 'Trả lời', replyTo: _message(target)),
        ],
      );
      await pumpChat(tester, repo);
      return repo;
    }

    Finder original(int seq) =>
        find.textContaining(RegExp('^Tin $seq(\n|\$)'), findRichText: true);

    for (final target in [1, 3, 150, 385, 399]) {
      testWidgets('chạm khung trích: cuộn tới tin $target', (tester) async {
        await pumpQuote(tester, target);
        final list = tester.getRect(find.byType(CustomScrollView));
        await tester.tap(find.byType(ReplyQuote));
        await tester.pumpAndSettle();

        final bubble = find.descendant(
          of: find.byType(MessageBubble),
          matching: original(target),
        );
        final rects = bubble.evaluate().map(
          (e) => tester.getRect(find.byElementPredicate((x) => x == e)),
        );
        expect(
          rects.any((r) => r.top >= list.top && r.bottom <= list.bottom),
          isTrue,
        );
        // Không hở khoảng trống phía trên tin cũ nhất.
        if (target == 1) {
          expect(
            tester.getRect(find.byType(MessageBubble).last).top,
            closeTo(list.top + 8, 1),
          );
        }
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(seconds: 2));
      });
    }

    testWidgets('khách thấy "Đã xem" và tên người của khu trọ đang nhập', (
      tester,
    ) async {
      final repo = _FakeChatRepository(
        stored: [
          _message(1, role: ChatSenderRole.tenant),
          _message(2, role: ChatSenderRole.tenant),
          _message(3),
        ],
      )..readReceipts = const [ChatReadModel(seq: 3)];
      final realtime = _FakeRealtimeClient();
      await tester.pumpWidget(
        _app(
          BlocProvider(
            create: (_) => ConversationBloc(
              conversationId: 'c-1',
              repository: repo,
              realtimeClient: realtime,
            ),
            child: const ConversationScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining(t('chatSeen')), findsOneWidget);

      realtime.emitPresence(RealtimeEntity.chatTyping, 'c-1', {
        'userId': 'u-lan',
        'name': 'Lan',
        'senderRole': 'staff',
      });
      await tester.pumpAndSettle();
      expect(
        find.text(t('chatTyping', {'name': 'Lan · Nhà trọ A'})),
        findsOneWidget,
      );
      await tester.pump(const Duration(seconds: 7));
    });

    testWidgets('từ tin cũ quay về tin mới nhất', (tester) async {
      final repo = await pumpQuote(tester, 150);
      await tester.tap(find.byType(ReplyQuote));
      await tester.pumpAndSettle();
      expect(repo.fetchLimits, [30, 100, 100, 100]);
      expect(find.text('Trả lời', findRichText: true), findsNothing);

      await tester.tap(find.byTooltip(t('chatScrollToLatest')));
      await tester.pumpAndSettle();
      expect(find.text('Trả lời', findRichText: true), findsOneWidget);
      expect(find.byTooltip(t('chatScrollToLatest')), findsNothing);
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('huỷ khi đang tìm tin gốc', (tester) async {
      final repo = await pumpQuote(tester, 1);
      repo.fetchGate = Completer<void>();
      await tester.tap(find.byType(ReplyQuote));
      await tester.pump();
      await tester.pump();
      expect(find.text(t('chatFindingMessage')), findsOneWidget);

      await tester.tap(find.text(t('cancel')));
      repo.fetchGate!.complete();
      await tester.pumpAndSettle();
      expect(find.text(t('chatFindingMessage')), findsNothing);
      expect(repo.fetchLimits, [30, 100]);
      expect(find.text('Trả lời', findRichText: true), findsOneWidget);
    });

    testWidgets('vuốt hoặc chọn từ menu để trả lời, gửi kèm mã tin gốc', (
      tester,
    ) async {
      final repo = _FakeChatRepository(stored: [_message(1), _message(2)]);
      await pumpChat(tester, repo);

      await tester.longPress(find.text('Tin 1', findRichText: true));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t('chatActionReply')));
      await tester.pumpAndSettle();
      expect(find.byType(ReplyQuote), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(ReplyQuote), findsNothing);

      await tester.drag(
        find.text('Tin 2', findRichText: true),
        const Offset(300, 0),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ReplyQuote), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Vâng');
      await tester.pump();
      repo.sendGate = Completer<void>();
      await tester.tap(find.widgetWithIcon(IconButton, Icons.send_rounded));
      await tester.pump();
      await tester.pump();
      // Khung trích chuyển từ ô nhập sang tin đang gửi.
      expect(
        find.descendant(
          of: find.byType(MessageBubble),
          matching: find.byType(ReplyQuote),
        ),
        findsOneWidget,
      );
      expect(find.byType(ReplyQuote), findsOneWidget);
      repo.sendGate!.complete();
      await tester.pumpAndSettle();
      expect(repo.sent.single.replyToId, 'm-2');
    });

    group('ghim', () {
      Finder pinNotice(String text) => find.text(
        t('chatSystemPinnedContent', {'name': 'Hùng', 'content': text}),
      );

      testWidgets('ghim từ menu, bỏ ghim từ danh sách', (tester) async {
        final repo = _FakeChatRepository(stored: [_message(1), _message(2)]);
        await pumpChat(tester, repo);
        expect(find.byType(PinnedBar), findsNothing);

        for (final text in ['Tin 1', 'Tin 2']) {
          await tester.longPress(find.text(text, findRichText: true).last);
          await tester.pumpAndSettle();
          await tester.tap(find.text(t('chatActionPin')));
          await tester.pumpAndSettle();
        }
        expect(pinNotice('Tin 1'), findsOneWidget);
        final bar = find.byType(PinnedBar);
        // Tin ghim sau hiện trước.
        expect(
          find.descendant(of: bar, matching: find.text('Tin 2')),
          findsOneWidget,
        );

        await tester.tap(
          find.descendant(of: bar, matching: find.text('2')),
        );
        await tester.pumpAndSettle();
        expect(find.byType(ListTile), findsNWidgets(2));
        await tester.tap(find.byTooltip(t('chatActionUnpin')).first);
        await tester.pumpAndSettle();
        expect(repo.actions, ['pin m-1', 'pin m-2', 'unpin m-2']);
        expect(
          find.descendant(of: bar, matching: find.text('Tin 1')),
          findsOneWidget,
        );
        expect(
          find.text(t('chatSystemUnpinned', {'name': 'Hùng'})),
          findsOneWidget,
        );
      });

      testWidgets('đủ 3 tin thì báo lỗi của server', (tester) async {
        final repo = _FakeChatRepository(stored: [_message(1)])
          ..actionError = const ClientException(message: 'Đủ 3', statusCode: 409);
        await pumpChat(tester, repo);
        await tester.longPress(find.text('Tin 1', findRichText: true));
        await tester.pumpAndSettle();
        await tester.tap(find.text(t('chatActionPin')));
        await tester.pumpAndSettle();
        expect(find.text('Đủ 3'), findsOneWidget);
        expect(find.byType(PinnedBar), findsNothing);
      });

      testWidgets('chạm thanh ghim: tải và cuộn tới tin cũ', (tester) async {
        final repo = _FakeChatRepository(
          stored: List.generate(200, (i) => _message(i + 1)),
        )..pins = [_pinned(_message(20))];
        await pumpChat(tester, repo);
        expect(find.text('Tin 20', findRichText: true), findsOneWidget);
        await tester.tap(find.byType(PinnedBar));
        await tester.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(MessageBubble),
            matching: find.text('Tin 20', findRichText: true),
          ),
          findsOneWidget,
        );
        await tester.pump(const Duration(seconds: 2));
      });
    });

    group('reaction', () {
      final bar = find.byType(MessageActionMenu);
      Finder choice(String emoji) =>
          find.descendant(of: bar, matching: find.text(emoji)).first;
      Future<void> pick(WidgetTester tester, String emoji) async {
        await tester.longPress(find.text('Tin 1', findRichText: true));
        await tester.pumpAndSettle();
        await tester.tap(choice(emoji));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
      }

      testWidgets('hiện ngay, đổi, chọn lại để bỏ', (tester) async {
        final repo = _FakeChatRepository(
          stored: [
            _message(1).copyWith(
              reactions: const [
                ChatReactionModel(emoji: '👍', userId: 'u-lan', name: 'Lan'),
              ],
            ),
          ],
        )..sendGate = Completer<void>();
        await pumpChat(tester, repo);
        expect(find.text('👍'), findsOneWidget);

        await pick(tester, '👍');
        expect(find.text('👍 2'), findsOneWidget);
        repo.sendGate!.complete();
        await tester.pumpAndSettle();
        await pick(tester, '❤️');
        await tester.pumpAndSettle();
        expect(find.text('👍❤️ 2'), findsOneWidget);

        await tester.tap(find.text('👍❤️ 2'));
        await tester.pumpAndSettle();
        expect(find.text('Lan · Nhà trọ A'), findsWidgets);
        expect(find.text(t('chatYouName')), findsOneWidget);
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();

        await pick(tester, '❤️');
        await tester.pumpAndSettle();
        expect(find.text('👍'), findsOneWidget);
        expect(repo.actions, [
          'react m-1 👍',
          'react m-1 ❤️',
          'react m-1 null',
        ]);
      });

      testWidgets('lỗi thì trả lại như cũ và báo', (tester) async {
        final repo = _FakeChatRepository(stored: [_message(1)])
          ..reactError = const ServerException(message: 'Hỏng');
        await pumpChat(tester, repo);
        await pick(tester, '😂');
        await tester.pumpAndSettle();
        expect(find.text('😂'), findsNothing);
        expect(find.text('Hỏng'), findsOneWidget);
      });

      testWidgets('tin đã thu hồi thì không thả được', (
        tester,
      ) async {
        final repo = _FakeChatRepository(
          stored: [_message(1), _message(2, isRecalled: true)],
        );
        await pumpChat(tester, repo);
        await tester.longPress(find.text(t('chatRecalled')));
        await tester.pumpAndSettle();
        expect(bar, findsOneWidget);
        expect(
          find.descendant(of: bar, matching: find.text('👍')),
          findsNothing,
        );
      });
    });

    group('thu hồi và xoá', () {
      final menu = find.byType(MessageActionMenu);
      Finder inMenu(String key) =>
          find.descendant(of: menu, matching: find.text(t(key)));
      Future<void> press(WidgetTester tester, String text) async {
        await tester.longPress(find.text(text, findRichText: true));
        await tester.pumpAndSettle();
      }

      Future<void> choose(WidgetTester tester, String key) async {
        await tester.tap(inMenu(key));
        await tester.pumpAndSettle();
        await tester.tap(find.text(t(key)).last);
        await tester.pumpAndSettle();
      }

      testWidgets('chỉ thu hồi được tin của mình trong 15 phút', (
        tester,
      ) async {
        ChatMessageModel mine(int seq, int minutes) => _message(
          seq,
          role: ChatSenderRole.tenant,
          createdAt: DateTime.now().subtract(Duration(minutes: minutes)),
        );
        await pumpChat(
          tester,
          _FakeChatRepository(stored: [mine(1, 16), mine(2, 14), _message(3)]),
        );
        for (final (text, allowed) in [
          ('Tin 1', false),
          ('Tin 2', true),
          ('Tin 3', false),
        ]) {
          await press(tester, text);
          expect(
            inMenu('chatActionRecall'),
            allowed ? findsOneWidget : findsNothing,
          );
          expect(inMenu('chatActionDelete'), findsOneWidget);
          await tester.tapAt(const Offset(5, 5));
          await tester.pumpAndSettle();
        }
      });

      testWidgets('thu hồi: mất nội dung ở tin, ở khung trích, chỉ còn xoá', (
        tester,
      ) async {
        final original = _message(1, role: ChatSenderRole.tenant);
        final repo = _FakeChatRepository(
          stored: [
            original,
            _message(2, content: 'Vâng', replyTo: original),
          ],
        );
        await pumpChat(tester, repo);
        expect(find.text('Tin 1', findRichText: true), findsNWidgets(2));

        await press(tester, 'Vâng');
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        await tester.longPress(
          find.text('Tin 1', findRichText: true).last,
        );
        await tester.pumpAndSettle();
        await choose(tester, 'chatActionRecall');
        expect(repo.actions, ['recall m-1']);
        expect(find.text('Tin 1', findRichText: true), findsNothing);
        expect(find.text(t('chatRecalled')), findsNWidgets(2));

        await tester.longPress(find.text(t('chatRecalled')).last);
        await tester.pumpAndSettle();
        expect(inMenu('chatActionDelete'), findsOneWidget);
        expect(inMenu('chatActionReply'), findsNothing);
        expect(inMenu('chatActionCopy'), findsNothing);
        expect(inMenu('chatActionRecall'), findsNothing);
      });

      testWidgets('server báo quá hạn thì giữ nguyên tin', (tester) async {
        final repo =
            _FakeChatRepository(
                stored: [_message(1, role: ChatSenderRole.tenant)],
              )
              ..actionError = const ServerException(
                message: 'Quá 15 phút',
                statusCode: 409,
              );
        await pumpChat(tester, repo);
        await press(tester, 'Tin 1');
        await choose(tester, 'chatActionRecall');
        expect(find.text('Quá 15 phút'), findsOneWidget);
        expect(find.text('Tin 1', findRichText: true), findsOneWidget);
      });

      testWidgets('xoá phía mình; chạm khung trích của tin đã xoá thì báo', (
        tester,
      ) async {
        final original = _message(1);
        final repo = _FakeChatRepository(
          stored: [
            original,
            _message(2, content: 'Vâng', replyTo: original),
          ],
        );
        await pumpChat(tester, repo);
        await tester.longPress(find.text('Tin 1', findRichText: true).last);
        await tester.pumpAndSettle();
        await choose(tester, 'chatActionDelete');
        expect(repo.actions, ['hide m-1']);
        expect(find.byType(MessageBubble), findsOneWidget);

        await tester.tap(find.byType(ReplyQuote));
        await tester.pumpAndSettle();
        expect(find.text(t('chatOriginalDeleted')), findsOneWidget);
      });
    });

    group('menu nhấn giữ', () {
      const image = ChatImageModel(url: 'http://x/f', thumbnailUrl: 'http://x/t');
      const photo = ChatMessageModel(
        id: 'm-9',
        seq: 9,
        conversationId: 'c-1',
        type: ChatMessageType.image,
        senderRole: ChatSenderRole.staff,
        images: [image, image],
      );
      final menu = find.byType(MessageActionMenu);
      Finder inMenu(String key) =>
          find.descendant(of: menu, matching: find.text(t(key)));

      testWidgets('sao chép: tên người thay cho mã nhắc', (tester) async {
        String? copied;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (call) async {
            if (call.method == 'Clipboard.setData') {
              copied = (call.arguments as Map)['text'] as String;
            }
            return null;
          },
        );
        addTearDown(
          () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          ),
        );
        const userId = '2c000000-0000-4000-8000-000000000004';
        await pumpChat(
          tester,
          _FakeChatRepository(
            stored: [
              const ChatMessageModel(
                id: 'm-1',
                seq: 1,
                conversationId: 'c-1',
                senderRole: ChatSenderRole.staff,
                content: 'Nhờ @[$userId] nhé',
                mentions: [ChatMentionModel(userId: userId, name: 'Tuấn')],
              ),
            ],
          ),
        );
        await tester.longPress(
          find.textContaining('Nhờ', findRichText: true),
        );
        await tester.pumpAndSettle();
        expect(inMenu('chatActionDownload'), findsNothing);
        await tester.tap(inMenu('chatActionCopy'));
        await tester.pumpAndSettle();
        expect(copied, 'Nhờ @Tuấn nhé');
        expect(menu, findsNothing);
      });

      testWidgets('tải về ảnh gốc, lỗi quyền thì hướng dẫn', (tester) async {
        final saver = _FakeImageSaver();
        await pumpChat(
          tester,
          _FakeChatRepository(stored: [photo]),
          saver: saver,
        );
        Future<void> download() async {
          await tester.longPress(find.byType(Image).first);
          await tester.pumpAndSettle();
          expect(inMenu('chatActionCopy'), findsNothing);
          await tester.tap(inMenu('chatActionDownload'));
          await tester.pumpAndSettle();
        }

        await download();
        expect(saver.saved.single, ['http://x/f', 'http://x/f']);
        expect(find.text(t('chatDownloaded', {'count': '2'})), findsOneWidget);

        saver.error = GalException(
          type: GalExceptionType.permissionDenied,
          platformException: PlatformException(code: 'ACCESS_DENIED'),
          stackTrace: StackTrace.empty,
        );
        await download();
        expect(find.text(t('chatDownloadDenied')), findsOneWidget);
      });

      testWidgets('khu trọ đã xoá: vẫn sao chép được, không trả lời được', (
        tester,
      ) async {
        final repo = _FakeChatRepository(stored: [_message(1)])
          ..workspace = const ChatWorkspaceModel(
            id: 'ws-1',
            name: 'Nhà trọ A',
            isDeleted: true,
          );
        await pumpChat(tester, repo);
        await tester.longPress(find.text('Tin 1', findRichText: true));
        await tester.pumpAndSettle();
        expect(inMenu('chatActionReply'), findsNothing);
        expect(inMenu('chatActionCopy'), findsOneWidget);
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
        expect(menu, findsNothing);
      });

      testWidgets('tin rất dài: menu vẫn nằm trọn trong màn hình', (
        tester,
      ) async {
        await pumpChat(
          tester,
          _FakeChatRepository(stored: [_message(1, content: 'dài ' * 500)]),
        );
        await tester.longPressAt(const Offset(200, 300));
        await tester.pumpAndSettle();
        final screen = Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
        final cell = tester.getRect(inMenu('chatActionCopy'));
        expect(screen.contains(cell.topLeft), isTrue);
        expect(screen.contains(cell.bottomRight), isTrue);
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets('tin ảnh: hiện lưới, chạm để xem toàn màn hình', (
      tester,
    ) async {
      const image = ChatImageModel(url: 'http://x/f', thumbnailUrl: 'http://x/t');
      final repo = _FakeChatRepository(
        stored: [
          const ChatMessageModel(
            id: 'm-1',
            seq: 1,
            conversationId: 'c-1',
            type: ChatMessageType.image,
            senderRole: ChatSenderRole.staff,
            images: [image, image, image],
          ),
        ],
      );
      await pumpChat(tester, repo);
      expect(find.byType(Image), findsNWidgets(3));

      await tester.tap(find.byType(Image).first);
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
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

    testWidgets('còn tin gửi lỗi thì hỏi lại trước khi thoát', (tester) async {
      final repo = _FakeChatRepository(stored: [_message(1)])
        ..sendError = const NoInternetException();
      await tester.pumpWidget(
        _app(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => BlocProvider(
                    create: (_) => ConversationBloc(
                      conversationId: 'c-1',
                      repository: repo,
                    ),
                    child: const ConversationScreen(),
                  ),
                ),
              ),
              child: const Text('mở'),
            ),
          ),
        ),
      );
      final back = find.byIcon(Icons.arrow_back_ios_new);
      await tester.tap(find.text('mở'));
      await tester.pumpAndSettle();
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(find.byType(ConversationScreen), findsNothing);

      await tester.tap(find.text('mở'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Alo');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();

      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(find.text(t('chatUnsentTitle')), findsOneWidget);
      await tester.tap(find.text(t('cancel')));
      await tester.pumpAndSettle();
      expect(find.text('Alo'), findsOneWidget);

      await tester.tap(back);
      await tester.pumpAndSettle();
      await tester.tap(find.text(t('chatUnsentLeave')));
      await tester.pumpAndSettle();
      expect(find.byType(ConversationScreen), findsNothing);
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

  group('ghim cuộc trò chuyện', () {
    Future<void> pumpList(WidgetTester tester, _FakeChatRepository repo) async {
      await tester.pumpWidget(
        _app(Scaffold(body: TenantConversationListScreen(repository: repo))),
      );
      await tester.pumpAndSettle();
    }

    Future<void> choose(WidgetTester tester, String key) async {
      await tester.longPress(find.text('Nhà trọ A'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t(key)));
      await tester.pumpAndSettle(const Duration(milliseconds: 600));
    }

    testWidgets('nhấn giữ để ghim rồi bỏ ghim', (tester) async {
      final repo = _FakeChatRepository();
      await pumpList(tester, repo);
      expect(find.byIcon(Icons.push_pin_rounded), findsNothing);

      await choose(tester, 'chatPinConversation');
      expect(find.byIcon(Icons.push_pin_rounded), findsOneWidget);

      await choose(tester, 'chatUnpinConversation');
      expect(find.byIcon(Icons.push_pin_rounded), findsNothing);
      expect(repo.actions, ['pin c-1 -', 'unpin c-1 -']);
    });

    testWidgets('menu mở cạnh ngón tay, chạm ra ngoài thì không đổi gì', (
      tester,
    ) async {
      final repo = _FakeChatRepository();
      await pumpList(tester, repo);
      final finger = tester.getCenter(find.text('Nhà trọ A'));
      await tester.longPressAt(finger);
      await tester.pumpAndSettle();
      final menu = tester.getRect(
        find.byType(PopupMenuItem<bool>),
      );
      expect((menu.top - finger.dy).abs(), lessThan(60));

      await tester.tapAt(const Offset(5, 590));
      await tester.pumpAndSettle();
      expect(find.text(t('chatPinConversation')), findsNothing);
      expect(repo.actions, isEmpty);
    });

    testWidgets('quá giới hạn thì báo lỗi của server', (tester) async {
      final repo = _FakeChatRepository()
        ..actionError = const ClientException(
          message: 'Đủ 5 cuộc',
          statusCode: 409,
        );
      await pumpList(tester, repo);
      await choose(tester, 'chatPinConversation');
      expect(find.text('Đủ 5 cuộc'), findsOneWidget);
      expect(find.byIcon(Icons.push_pin_rounded), findsNothing);
      await tester.pumpAndSettle(const Duration(seconds: 5));
    });
  });

  group('Phía khu trọ', () {
    late PermissionCubit permissions;

    void allow({bool isOwner = false, Set<String> keys = const {}}) =>
        permissions.emit(
          PermissionState.fromList([
            WorkspacePermission(
              workspaceId: 'ws-1',
              isOwner: isOwner,
              permissions: keys,
            ),
          ]),
        );

    Future<void> pump(WidgetTester tester, Widget child) async {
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
          child: _app(child),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> pumpChat(
      WidgetTester tester,
      _FakeChatRepository repo, [
      IRealtimeClient? realtime,
    ]) => pump(
      tester,
      BlocProvider(
        create: (_) => ConversationBloc(
          conversationId: 'c-1',
          workspaceId: 'ws-1',
          repository: repo,
          realtimeClient: realtime,
        ),
        child: const ConversationScreen(),
      ),
    );

    setUp(() => permissions = PermissionCubit());
    tearDown(() => permissions.close());

    testWidgets('thanh dưới: chỉ xem → Tham gia → ô nhập', (tester) async {
      allow(keys: {Perm.chatView});
      final repo = _FakeChatRepository(stored: [_message(1)]);
      await pumpChat(tester, repo);
      expect(find.text(t('chatViewOnly')), findsOneWidget);

      allow(keys: {Perm.chatView, Perm.chatReply});
      await tester.pumpAndSettle();
      expect(find.text(t('chatViewOnly')), findsNothing);
      await tester.tap(find.text(t('chatJoin')));
      await tester.pumpAndSettle();
      expect(repo.actions, ['join']);
      expect(find.byType(ChatComposer), findsOneWidget);

      allow(keys: {Perm.chatView});
      await tester.pumpAndSettle();
      expect(find.byType(ChatComposer), findsNothing);
    });

    testWidgets('đã xem: ở tin của mình khách đã đọc, không ở ghi chú', (
      tester,
    ) async {
      allow(isOwner: true);
      ChatMessageModel mine(int seq, {bool isInternal = false}) =>
          ChatMessageModel(
            id: 'm-$seq',
            seq: seq,
            conversationId: 'c-1',
            senderRole: ChatSenderRole.landlord,
            senderId: 'u-lan',
            content: 'Tin $seq',
            isInternal: isInternal,
          );
      final repo = _FakeChatRepository(
        stored: [mine(1), mine(2), mine(3, isInternal: true), mine(4)],
      )..readReceipts = const [ChatReadModel(userId: 'u-toan', seq: 3)];
      final realtime = _FakeRealtimeClient();
      await pumpChat(tester, repo, realtime);
      Finder seenIn(int seq) => find.descendant(
        of: find.ancestor(
          of: find.text('Tin $seq'),
          matching: find.byType(MessageBubble),
        ),
        matching: find.text(t('chatSeen')),
      );
      expect(find.text(t('chatSeen')), findsOneWidget);
      expect(seenIn(2), findsOneWidget);

      void read(String id, int seq) => realtime.emitPresence(
        RealtimeEntity.chatRead,
        id,
        {'userId': 'u-toan', 'name': 'Toàn', 'seq': '$seq'},
      );
      read('c-khác', 4);
      await tester.pumpAndSettle();
      expect(seenIn(2), findsOneWidget);
      read('c-1', 4);
      await tester.pumpAndSettle();
      expect(seenIn(4), findsOneWidget);
      // Sự kiện cũ tới muộn không kéo lùi.
      read('c-1', 1);
      await tester.pumpAndSettle();
      expect(seenIn(4), findsOneWidget);
    });

    testWidgets('đang nhập: báo tối đa 3 giây một lần, viết ghi chú thì không', (
      tester,
    ) async {
      allow(isOwner: true);
      final repo = _FakeChatRepository(stored: [_message(1)]);
      await pumpChat(tester, repo);
      await tester.enterText(find.byType(TextField), 'a');
      await tester.enterText(find.byType(TextField), 'ab');
      await tester.pump();
      expect(repo.typingCalls, 1);
      await tester.pump(const Duration(seconds: 4));
      await tester.enterText(find.byType(TextField), 'abc');
      await tester.pump();
      expect(repo.typingCalls, 2);
      await tester.pump(const Duration(seconds: 4));
      await tester.enterText(find.byType(TextField), '');
      await tester.pump();
      expect(repo.typingCalls, 2);

      await tester.tap(find.text(t('chatNote')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'ghi chú kín');
      await tester.pump(const Duration(seconds: 4));
      expect(repo.typingCalls, 2);
    });

    testWidgets('hiện người đang nhập, tắt sau 6 giây hoặc khi tin tới', (
      tester,
    ) async {
      allow(isOwner: true);
      final repo = _FakeChatRepository(stored: [_message(1)]);
      final realtime = _FakeRealtimeClient();
      await pumpChat(tester, repo, realtime);
      void typing(String userId, String name, String role) =>
          realtime.emitPresence(RealtimeEntity.chatTyping, 'c-1', {
            'userId': userId,
            'name': name,
            'senderRole': role,
          });
      final line = find.text(t('chatTyping', {'name': 'Toàn'}));

      // Chính mình đang nhập ở máy khác thì không hiện.
      typing('u-lan', 'Lan', 'staff');
      await tester.pumpAndSettle();
      expect(find.text(t('chatTyping', {'name': 'Lan'})), findsNothing);

      typing('u-toan', 'Toàn', 'tenant');
      await tester.pump(const Duration(seconds: 4));
      expect(line, findsOneWidget);
      typing('u-toan', 'Toàn', 'tenant');
      await tester.pump(const Duration(seconds: 4));
      expect(line, findsOneWidget, reason: 'tín hiệu mới thì đếm lại');
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(line, findsNothing);

      typing('u-toan', 'Toàn', 'tenant');
      typing('u-tuan', 'Tuấn', 'staff');
      await tester.pumpAndSettle();
      expect(
        find.text(t('chatTypingMany', {'name': 'Toàn', 'count': '1'})),
        findsOneWidget,
      );
      realtime.emitMessage({
        'id': 'm-9',
        'seq': '9',
        'conversationId': 'c-1',
        'type': 'text',
        'senderRole': 'tenant',
        'sender': {'id': 'u-toan', 'name': 'Toàn'},
        'content': 'Xong',
      });
      await tester.pumpAndSettle();
      expect(find.text(t('chatTyping', {'name': 'Tuấn'})), findsOneWidget);
      await tester.pump(const Duration(seconds: 7));
    });

    testWidgets('có lại quyền trả lời thì thành viên cũ thấy ngay ô nhập', (
      tester,
    ) async {
      allow(keys: {Perm.chatView});
      final repo = _FakeChatRepository();
      await pumpChat(tester, repo);
      expect(find.text(t('chatViewOnly')), findsOneWidget);

      repo.setMembers(isMember: true, canLeave: true);
      allow(keys: {Perm.chatView, Perm.chatReply});
      await tester.pumpAndSettle();
      expect(find.byType(ChatComposer), findsOneWidget);
    });

    testWidgets('tin đến lúc mở bảng thành viên được đánh dấu đã đọc khi đóng', (
      tester,
    ) async {
      allow(isOwner: true);
      final repo = _FakeChatRepository(stored: [_message(1)]);
      final realtime = _FakeRealtimeClient();
      await pumpChat(tester, repo, realtime);
      await tester.pump(const Duration(seconds: 2));
      expect(repo.reads, [1]);

      await tester.tap(find.byIcon(Icons.group_outlined));
      await tester.pumpAndSettle();
      realtime.emitMessage({
        'id': 'm-2',
        'seq': '2',
        'conversationId': 'c-1',
        'type': 'text',
        'senderRole': 'tenant',
        'content': 'Tin mới',
      });
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      expect(repo.reads, [1]);

      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      expect(repo.reads, [1, 2]);
    });

    testWidgets('nhắc tên: tin đang gửi và tin nhận về đều hiện tên', (
      tester,
    ) async {
      allow(isOwner: true);
      const lanId = '11111111-1111-4111-8111-111111111111';
      final repo = _FakeChatRepository()
        ..mentionables = const [ChatMentionModel(userId: lanId, name: 'Lan')]
        ..sendGate = Completer<void>();
      final realtime = _FakeRealtimeClient();
      await pumpChat(tester, repo, realtime);

      await tester.enterText(find.byType(TextField), '@la');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lan'));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pumpAndSettle();
      expect(repo.sent.single.content, '@[$lanId]');
      expect(find.textContaining('@Lan', findRichText: true), findsOneWidget);
      repo.sendGate!.complete();
      await tester.pumpAndSettle();

      realtime.emitMessage({
        'id': 'm-9',
        'seq': '9',
        'conversationId': 'c-1',
        'type': 'text',
        'senderRole': 'staff',
        'content': 'Hỏi @[$lanId] nhé',
        'mentions': [
          {'userId': lanId, 'name': 'Lan Anh', 'isOwner': false},
        ],
      });
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Hỏi @Lan Anh nhé', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('isShowing chỉ đúng khi màn chat đang ở trên cùng', (
      tester,
    ) async {
      allow(isOwner: true);
      await pumpChat(tester, _FakeChatRepository());
      expect(ConversationScreen.isShowing('c-1'), isTrue);
      expect(ConversationScreen.isShowing('c-2'), isFalse);

      await tester.tap(find.byIcon(Icons.group_outlined));
      await tester.pumpAndSettle();
      expect(ConversationScreen.isShowing('c-1'), isFalse);

      await tester.pumpWidget(const SizedBox());
      expect(ConversationScreen.isShowing('c-1'), isFalse);
    });

    testWidgets('chủ trọ trả lời được ngay', (tester) async {
      allow(isOwner: true);
      await pumpChat(tester, _FakeChatRepository());
      expect(find.byType(ChatComposer), findsOneWidget);
    });

    group('ghi chú nội bộ', () {
      final send = find.widgetWithIcon(IconButton, Icons.send_rounded);
      Finder noteBubble(String text) => find.byWidgetPredicate(
        (w) => w is MessageBubble && w.isInternal && w.content == text,
      );

      testWidgets('mỗi chế độ một bản nháp, gửi xong giữ chế độ', (
        tester,
      ) async {
        allow(isOwner: true);
        final repo = _FakeChatRepository(stored: [_message(1)]);
        await pumpChat(tester, repo);
        expect(find.text(t('chatNotePrivacy')), findsNothing);

        await tester.tap(find.text(t('chatNote')));
        await tester.pumpAndSettle();
        expect(find.text(t('chatNotePrivacy')), findsOneWidget);
        await tester.enterText(find.byType(TextField), 'Khách khó tính');
        await tester.pump();

        await tester.tap(find.text(t('chatReplyTenant')));
        await tester.pumpAndSettle();
        expect(find.text('Khách khó tính'), findsNothing);
        expect(tester.widget<IconButton>(send).onPressed, isNull);

        await tester.tap(find.text(t('chatNote')));
        await tester.pumpAndSettle();
        await tester.tap(send);
        await tester.pumpAndSettle();
        expect(repo.sent.single.isInternal, isTrue);
        expect(noteBubble('Khách khó tính'), findsOneWidget);
        expect(find.text(t('chatNotePrivacy')), findsOneWidget);

        await tester.tap(find.text(t('chatReplyTenant')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Chào bạn');
        await tester.pump();
        await tester.tap(send);
        await tester.pumpAndSettle();
        expect(repo.sent.last.isInternal, isFalse);
      });

      testWidgets('gửi lại ghi chú lỗi vẫn là ghi chú', (tester) async {
        allow(isOwner: true);
        final repo = _FakeChatRepository()
          ..sendError = const NoInternetException();
        await pumpChat(tester, repo);
        await tester.tap(find.text(t('chatNote')));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField), 'Mật');
        await tester.pump();
        await tester.tap(send);
        await tester.pumpAndSettle();

        repo.sendError = null;
        await tester.tap(find.textContaining(t('chatRetry')));
        await tester.pumpAndSettle();
        expect(repo.sent.map((s) => s.isInternal), [true, true]);
      });

      testWidgets('trích ghi chú thì chuyển sang viết ghi chú', (tester) async {
        allow(isOwner: true);
        final repo = _FakeChatRepository(
          stored: [_message(1, content: 'Bớt 200k', isInternal: true)],
        );
        await pumpChat(tester, repo);
        await tester.longPress(find.text('Bớt 200k', findRichText: true));
        await tester.pumpAndSettle();
        await tester.tap(find.text(t('chatActionReply')));
        await tester.pumpAndSettle();
        expect(find.text(t('chatNotePrivacy')), findsOneWidget);
        expect(find.byType(ReplyQuote), findsOneWidget);

        // Phần trích không theo sang tin gửi khách.
        await tester.tap(find.text(t('chatReplyTenant')));
        await tester.pumpAndSettle();
        expect(find.byType(ReplyQuote), findsNothing);
        await tester.enterText(find.byType(TextField), 'Dạ vâng');
        await tester.pump();
        await tester.tap(send);
        await tester.pumpAndSettle();
        expect(repo.sent.single.replyToId, isNull);
      });

      testWidgets('đổi chế độ thì đóng bảng emoji của ô vừa ẩn', (
        tester,
      ) async {
        allow(isOwner: true);
        await pumpChat(tester, _FakeChatRepository());
        await tester.tap(find.byIcon(Icons.emoji_emotions_outlined));
        await tester.pump();
        expect(find.byIcon(Icons.keyboard_outlined), findsOneWidget);
        await tester.tap(find.text(t('chatNote')));
        await tester.pumpAndSettle();
        expect(
          find.byIcon(Icons.keyboard_outlined, skipOffstage: false),
          findsNothing,
        );
      });

      test('dòng xem trước có ổ khoá', () {
        final note = _message(1, content: 'Bớt 200k', isInternal: true);
        expect(
          ChatFormatter.workspacePreview(note, 'u-toi'),
          '${ChatFormatter.noteMark} Lan: Bớt 200k',
        );
      });
    });

    testWidgets('tham gia lỗi thì báo và giữ nút Tham gia', (tester) async {
      allow(keys: {Perm.chatView, Perm.chatReply});
      final repo = _FakeChatRepository()
        ..actionError = const ForbiddenException(message: 'Không được');
      await pumpChat(tester, repo);
      await tester.tap(find.text(t('chatJoin')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Không được'), findsOneWidget);
      expect(find.text(t('chatJoin')), findsOneWidget);
    });

    testWidgets('tên người gửi và tin hệ thống', (tester) async {
      allow(isOwner: true);
      ChatMessageModel system(int seq, ChatSystemEvent event) =>
          ChatMessageModel(
            id: 'm-$seq',
            seq: seq,
            conversationId: 'c-1',
            type: ChatMessageType.system,
            senderRole: ChatSenderRole.system,
            systemEvent: event,
            systemTargetName: 'Lan',
          );
      await pumpChat(
        tester,
        _FakeChatRepository(
          stored: [
            _message(1, role: ChatSenderRole.tenant),
            _message(2),
            const ChatMessageModel(
              id: 'm-3',
              seq: 3,
              conversationId: 'c-1',
              senderRole: ChatSenderRole.staff,
              senderId: 'u-lan',
              senderName: 'Lan',
              content: 'Tin của tôi',
            ),
            system(4, ChatSystemEvent.joined),
            system(5, ChatSystemEvent.added),
            system(6, ChatSystemEvent.left),
            system(7, ChatSystemEvent.removed),
          ],
        ),
      );
      // Tiêu đề và tên trên tin của người thuê.
      expect(find.text('Toàn'), findsNWidgets(2));
      // Chỉ tin của đồng nghiệp hiện tên, tin của mình thì không.
      expect(find.text('Lan · Nhà trọ A'), findsOneWidget);
      expect(find.text('Lan đã tham gia hỗ trợ'), findsOneWidget);
      expect(find.text('Chủ trọ đã thêm Lan'), findsOneWidget);
      expect(find.text('Lan đã rời cuộc trò chuyện'), findsOneWidget);
      expect(find.text('Chủ trọ đã gỡ Lan'), findsOneWidget);
    });

    testWidgets('chủ trọ gỡ thành viên, không gỡ được chính mình', (
      tester,
    ) async {
      allow(isOwner: true);
      final repo = _FakeChatRepository()
        ..setMembers(
          isMember: true,
          members: const [
            ConversationMemberModel(userId: 'u-h', name: 'Hùng', isOwner: true),
            ConversationMemberModel(
              userId: 'u-t',
              name: 'Tuấn',
              isAssigned: true,
            ),
          ],
        );
      await pumpChat(tester, repo);
      await tester.tap(find.byIcon(Icons.group_outlined));
      await tester.pumpAndSettle();
      expect(find.text(t('chatOwnerBadge')), findsOneWidget);
      expect(find.text(t('chatAssignedBadge')), findsOneWidget);
      expect(find.text(t('chatLeave')), findsNothing);
      expect(find.byIcon(Icons.person_remove_outlined), findsOneWidget);

      await tester.tap(find.byIcon(Icons.person_remove_outlined));
      await tester.pumpAndSettle();
      expect(repo.actions, isEmpty);
      await tester.tap(find.text(t('confirm')));
      await tester.pumpAndSettle();
      expect(repo.actions, ['remove u-t']);
    });

    testWidgets('tự rời thì quay về nút Tham gia', (tester) async {
      allow(keys: {Perm.chatView, Perm.chatReply});
      final repo = _FakeChatRepository();
      await repo.join('ws-1', 'c-1');
      await pumpChat(tester, repo);
      await tester.tap(find.byIcon(Icons.group_outlined));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.person_remove_outlined), findsNothing);
      await tester.tap(find.text(t('chatLeave')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t('confirm')));
      await tester.pumpAndSettle();
      expect(repo.actions.last, 'leave');
      expect(find.text(t('chatJoin')), findsOneWidget);
    });

    testWidgets('bị chủ trọ gỡ thì mất ô nhập ngay qua realtime', (
      tester,
    ) async {
      allow(keys: {Perm.chatView, Perm.chatReply});
      final realtime = _FakeRealtimeClient();
      final repo = _FakeChatRepository()..setMembers(isMember: true);
      await pumpChat(tester, repo, realtime);
      expect(find.byType(ChatComposer), findsOneWidget);

      repo.setMembers();
      realtime.emitConversation('c-1');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.byType(ChatComposer), findsNothing);
      expect(find.text(t('chatJoin')), findsOneWidget);
    });

    testWidgets('thẻ khu trọ: tên khách, số cần xử lý, giữ bộ lọc khi mở', (
      tester,
    ) async {
      allow(isOwner: true);
      final repo = _FakeChatRepository();
      await pump(
        tester,
        Scaffold(body: ChatWorkspaceListScreen(repository: repo)),
      );
      expect(find.text(t('chatWorkspaceEmpty')), findsOneWidget);

      repo.summaries = [
        ChatWorkspaceSummaryModel(
          workspace: _workspace,
          total: 9,
          awaiting: 3,
          mentioned: 1,
          unread: 5,
          attention: 2,
          lastMessage: _message(
            1,
            role: ChatSenderRole.tenant,
            content: 'Phòng còn không ạ?',
          ),
        ),
      ];
      allow(isOwner: true, keys: {Perm.chatView});
      await tester.pumpAndSettle();
      expect(find.text('Lan: Phòng còn không ạ?'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(
        find.text(
          '${t('chatSummaryAwaiting', {'count': '3'})} · '
          '${t('chatSummaryMentioned', {'count': '1'})}',
        ),
        findsOneWidget,
      );
      // Một khu trọ thì không cần tìm kiếm và lọc.
      expect(find.byType(TextField), findsNothing);
      expect(find.byType(ChoiceChip), findsNothing);

      repo.summaries = [
        ...repo.summaries,
        const ChatWorkspaceSummaryModel(
          workspace: ChatWorkspaceModel(id: 'ws-2', name: 'Khu Bình Dân'),
          unread: 1,
        ),
      ];
      allow(isOwner: true, keys: {Perm.chatView, Perm.chatReply});
      await tester.pumpAndSettle();
      expect(find.text(t('chatWorkspaceNoMessage')), findsOneWidget);
      // Chưa đọc nhưng không cần xử lý thì chỉ có chấm, không có số.
      expect(find.byType(Badge), findsNWidgets(2));
      expect(find.text('1'), findsNothing);

      await tester.tap(find.text(t('chatFilterAwaiting')));
      await tester.pumpAndSettle();
      expect(find.text('Khu Bình Dân'), findsNothing);
      await tester.tap(find.text('Lan: Phòng còn không ạ?'));
      await tester.pumpAndSettle();
      expect(find.text('lọc ConversationFilter.awaiting'), findsOneWidget);
    });

    testWidgets('tab khu trọ: tìm theo tên/mã', (tester) async {
      allow(isOwner: true, keys: {Perm.chatView});
      final repo = _FakeChatRepository();
      await pump(
        tester,
        Scaffold(body: ChatWorkspaceListScreen(repository: repo)),
      );

      repo.summaries = [
        for (final (index, name) in const [
          'Nhà trọ A',
          'Khu Bình Dân',
          'Khu C',
          'Khu D',
          'Khu E',
        ].indexed)
          ChatWorkspaceSummaryModel(
            workspace: ChatWorkspaceModel(
              id: 'ws-$index',
              name: name,
              code: 'MA00$index',
            ),
          ),
      ];
      allow(isOwner: true, keys: {Perm.chatView, Perm.chatReply});
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'binh dan');
      await tester.pumpAndSettle();
      expect(find.text('Khu Bình Dân'), findsOneWidget);
      expect(find.text('Nhà trọ A'), findsNothing);

      await tester.enterText(find.byType(TextField), 'ma000');
      await tester.pumpAndSettle();
      expect(find.text('Nhà trọ A'), findsOneWidget);
      expect(find.text('Khu Bình Dân'), findsNothing);

      await tester.enterText(find.byType(TextField), 'xyz');
      await tester.pumpAndSettle();
      expect(find.text(t('chatSearchEmpty')), findsOneWidget);
    });

    testWidgets('danh sách: lọc, tìm kiếm, mở cuộc trò chuyện', (tester) async {
      allow(isOwner: true);
      final repo = _FakeChatRepository();
      await pump(
        tester,
        ConversationListScreen(
          workspaceId: 'ws-1',
          initialFilter: ConversationFilter.awaiting,
          repository: repo,
        ),
      );
      expect(repo.queries.last, containsPair('filter', 'awaiting'));
      expect(find.text('Mai'), findsOneWidget);
      expect(find.text('Lan: Chào bạn'), findsOneWidget);
      // Chip lọc và nhãn trên dòng.
      expect(find.text(t('chatAwaitingLabel')), findsNWidgets(2));

      await tester.tap(find.text(t('chatFilterAll')));
      await tester.pumpAndSettle();
      expect(find.text('Toàn'), findsOneWidget);
      expect(find.text('Mai'), findsNothing);

      await tester.tap(find.byIcon(Icons.search_rounded));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'toan');
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(repo.queries.last, containsPair('search', 'toan'));

      await tester.longPress(find.text('Toàn'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t('chatPinConversation')));
      await tester.pumpAndSettle(const Duration(milliseconds: 600));
      expect(repo.actions, ['pin c-1 ws-1']);
      expect(find.byIcon(Icons.push_pin_rounded), findsOneWidget);

      await tester.tap(find.text('Toàn'));
      await tester.pumpAndSettle();
      expect(
        find.text('mở {conversationId: c-1, workspaceId: ws-1}'),
        findsOneWidget,
      );
    });
  });

  testWidgets('badge tab: theo realtime, thao tác tại máy và đăng xuất', (
    tester,
  ) async {
    final repo = _FakeChatRepository()..badge = 2;
    final realtime = _FakeRealtimeClient();
    final cubit = ChatBadgeCubit(repository: repo, realtimeClient: realtime);
    addTearDown(cubit.close);
    Future<void> settle() async {
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
    }

    await tester.pumpWidget(
      BlocProvider.value(
        value: cubit,
        child: const MaterialApp(home: ChatBadge(child: Icon(Icons.chat))),
      ),
    );
    realtime.emitConversation('c-1');
    await settle();
    expect(cubit.state.total, 0, reason: 'chưa đăng nhập thì không tải');

    await cubit.load();
    await settle();
    expect(find.text('2'), findsOneWidget);

    repo.badge = 3;
    realtime.emitConversation('c-1');
    await settle();
    expect(find.text('3'), findsOneWidget);

    repo.badge = 120;
    repo.notifyLocalChange();
    await settle();
    expect(find.text('99+'), findsOneWidget);

    cubit.clear();
    realtime.emitConversation('c-1');
    await settle();
    expect(cubit.state.total, 0);
  });

  test('đổi bộ lọc nhanh: kết quả cũ về sau không đè kết quả mới', () async {
    final gates = <String, Completer<void>>{
      'a': Completer<void>(),
      'b': Completer<void>(),
    };
    final bloc = ConversationListBloc<String>(
      fetchPage: (query) async {
        final filter = query['filter'] as String;
        await gates[filter]!.future;
        return PaginationModel(
          data: [filter],
          total: 1,
          page: 1,
          limit: 20,
          totalPages: 1,
        );
      },
      getId: (item) => item,
      onLocalChange: const Stream.empty(),
    );
    addTearDown(bloc.close);
    bloc
      ..add(const ConversationListLoadEvent(query: {'filter': 'a'}))
      ..add(const ConversationListLoadEvent(query: {'filter': 'b'}));
    await _settle();
    gates['b']!.complete();
    await _settle();
    gates['a']!.complete();
    await _settle();
    expect((bloc.state as ConversationListLoaded<String>).conversations, ['b']);
  });
}
