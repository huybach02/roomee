import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:gal/gal.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/media/image_saver.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/permission/permission_cubit.dart';
import 'package:roomee/core/permission/permission_keys.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/screens/loading_screen.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_banner.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_confirm_dialog.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/app_image_picker.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/chat/chat_formatter.dart';
import 'package:roomee/core/models/chat_message_model.dart';
import 'package:roomee/core/models/conversation_model.dart';
import 'package:roomee/core/models/internal_chat_model.dart';
import 'package:roomee/features/chat/presentation/bloc/conversation_bloc.dart';
import 'package:roomee/features/chat/presentation/widgets/chat_composer.dart';
import 'package:roomee/features/chat/presentation/widgets/chat_message_list.dart';
import 'package:roomee/features/chat/presentation/widgets/conversation_members_sheet.dart';
import 'package:roomee/features/chat/presentation/widgets/internal_chat_avatar.dart';
import 'package:roomee/features/chat/presentation/widgets/message_action_menu.dart';
import 'package:roomee/features/chat/presentation/widgets/message_bubble.dart';
import 'package:roomee/features/chat/presentation/widgets/message_reactions_sheet.dart';
import 'package:roomee/features/chat/presentation/widgets/pinned_messages.dart';
import 'package:roomee/features/chat/presentation/widgets/reply_quote.dart';
import 'package:roomee/features/chat/presentation/widgets/system_message_tile.dart';
import 'package:roomee/features/chat/presentation/widgets/workspace_composer.dart';
import 'package:roomee/features/home/data/home_listing_repository.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

class ConversationScreen extends StatefulWidget {
  final IHomeListingRepository? listingRepository;
  final ImageSaver? imageSaver;

  const ConversationScreen({
    super.key,
    this.listingRepository,
    this.imageSaver,
  });

  /// Người dùng đang nhìn thấy cuộc trò chuyện [conversationId].
  static bool isShowing(String? conversationId) =>
      conversationId != null &&
      _ConversationScreenState._opened.any(
        (screen) =>
            screen._bloc.state.conversationId == conversationId &&
            (ModalRoute.of(screen.context)?.isCurrent ?? true),
      );

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen>
    with WidgetsBindingObserver {
  static final Set<_ConversationScreenState> _opened = {};

  final GlobalKey<ChatMessageListState> _listKey = GlobalKey();
  ChatMessageModel? _replyingTo;

  /// Tin đang được trích trong ghi chú, tách riêng để không lẫn sang tin gửi khách.
  ChatMessageModel? _notingTo;
  bool _isNoteMode = false;

  /// Tin sẽ cuộn tới sau khi tải xong.
  String? _jumpTargetId;
  bool _isOpeningListing = false;
  bool _isDownloading = false;

  ConversationBloc get _bloc => context.read<ConversationBloc>();

  @override
  void initState() {
    super.initState();
    _opened.add(this);
    WidgetsBinding.instance.addObserver(this);
    _bloc.add(const ConversationLoadEvent());
  }

  @override
  void dispose() {
    _opened.remove(this);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _markSeen();
  }

  /// Chỉ tính là đã đọc khi app đang mở và màn này nằm trên cùng.
  void _markSeen() {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    final isForeground =
        lifecycle == null || lifecycle == AppLifecycleState.resumed;
    if (isForeground && (ModalRoute.of(context)?.isCurrent ?? true)) {
      _bloc.add(const ConversationSeenEvent());
    }
  }

  /// Tin gửi lỗi chỉ nằm trên màn này, thoát ra là mất.
  Future<void> _confirmLeave() async {
    final confirmed = await AppConfirmDialog.show(
      context,
      title: t('chatUnsentTitle'),
      message: t('chatUnsentConfirm'),
      confirmText: t('chatUnsentLeave'),
      isDanger: true,
    );
    if (confirmed == true && mounted) Navigator.of(context).pop();
  }

  void _send(
    String content,
    List<ChatMentionModel> mentions,
    List<File> images, {
    bool isInternal = false,
  }) {
    _bloc.add(
      ConversationSendEvent(
        content,
        mentions: mentions,
        images: images,
        replyTo: _replyTarget(_bloc.state, isNote: isInternal),
        isInternal: isInternal,
      ),
    );
    _setReplyTarget(null, isNote: isInternal);
    _listKey.currentState?.scrollToLatest();
  }

  void _setReplyTarget(ChatMessageModel? message, {required bool isNote}) {
    setState(() => isNote ? _notingTo = message : _replyingTo = message);
  }

  /// Tin đang được trích; bị thu hồi hoặc xoá trong lúc soạn thì bỏ trích.
  ChatMessageModel? _replyTarget(
    ConversationState state, {
    required bool isNote,
  }) {
    final id = (isNote ? _notingTo : _replyingTo)?.id;
    return state.messages
        .where((m) => m.id == id && !m.isRecalled)
        .firstOrNull;
  }

  /// Trích một ghi chú thì chỉ viết được ghi chú.
  void _reply(ChatMessageModel message) {
    final isNote = _isNoteMode || message.isInternal;
    _isNoteMode = isNote;
    _setReplyTarget(message, isNote: isNote);
  }

  String? get _currentUserId {
    final authState = context.read<AuthBloc>().state;
    return authState is Authenticated ? authState.user?.id : null;
  }

  /// Tên người gửi trong khung trích.
  String _quoteName(ChatMessageModel message, ConversationState state) {
    final name = _senderLabel(message, state);
    return message.isInternal ? '${ChatFormatter.noteMark} $name' : name;
  }

  String _senderLabel(ChatMessageModel message, ConversationState state) {
    final isTenant = message.senderRole == ChatSenderRole.tenant;
    final detail = state.detail;
    final isMine = state.isTenantSide
        ? isTenant
        : !isTenant && message.senderId == _currentUserId;
    if (isMine) return t('chatYouName');
    if (state.internal != null) return _internalSenderName(message);
    return isTenant
        ? ChatFormatter.tenantName(detail?.tenant.name)
        : ChatFormatter.senderName(message, state.workspace?.name ?? '');
  }

  String _internalSenderName(ChatMessageModel message) =>
      ChatFormatter.internalName(
        message.senderName,
        isOwner: message.senderRole == ChatSenderRole.landlord,
      );

  Widget? _buildQuote(ChatMessageModel? replyTo, ConversationState state) {
    if (replyTo == null) return null;
    return ReplyQuote(
      message: replyTo,
      senderName: _quoteName(replyTo, state),
      onTap: () => _jumpTo(replyTo),
    );
  }

  void _jumpTo(ChatMessageModel message) {
    _jumpTargetId = message.id;
    _bloc.add(ConversationFindMessageEvent(message));
  }

  Widget _buildSystemMessage(ChatMessageModel message, String text) {
    final pinned = message.replyTo;
    return SystemMessageTile(
      text: text,
      onTap: pinned != null ? () => _jumpTo(pinned) : null,
    );
  }

  Future<void> _openPins(ConversationState state) async {
    final result = await PinnedMessagesSheet.show(
      context,
      pins: state.pins,
      nameOf: (message) => _senderLabel(message, state),
      canUnpin: _canSend(state),
    );
    if (!mounted) return;
    _markSeen();
    if (result == null) return;
    if (result.isUnpin) {
      _bloc.add(ConversationPinEvent(result.message.id, isPinned: false));
    } else {
      _jumpTo(result.message);
    }
  }

  Widget? _buildReplyingQuote(ConversationState state, {bool isNote = false}) {
    final message = _replyTarget(state, isNote: isNote);
    if (message == null) return null;
    return ReplyQuote(
      message: message,
      senderName: _quoteName(message, state),
      onRemove: () => _setReplyTarget(null, isNote: isNote),
    );
  }

  /// null khi người đang xem không gửi tin được.
  VoidCallback? _replyAction(ChatMessageModel message, ConversationState state) {
    if (message.isRecalled || !_canSend(state)) return null;
    return () => _reply(message);
  }

  bool _canSend(ConversationState state) {
    final internal = state.internal;
    if (internal != null) return internal.canSend;
    final detail = state.detail;
    return detail == null
        ? state.workspace?.isDeleted == false
        : _canSendAsWorkspace(detail);
  }

  void Function(Rect rect, Widget bubble) _menuAction(
    ChatMessageModel message,
    ConversationState state, {
    required bool isMine,
  }) {
    // Tính lúc mở menu, vì hạn thu hồi trôi qua mà màn hình không vẽ lại.
    List<MessageAction> actions() => [
      if (_replyAction(message, state) != null) MessageAction.reply,
      if (message.content != null) MessageAction.copy,
      if (!message.isRecalled && _canSend(state))
        message.pinnedAt == null ? MessageAction.pin : MessageAction.unpin,
      if (message.images.isNotEmpty) MessageAction.download,
      if (isMine && _canSend(state) && _isRecallable(message))
        MessageAction.recall,
      MessageAction.hide,
    ];

    return (rect, bubble) async {
      final userId = state.isTenantSide ? null : _currentUserId;
      final myReaction = message.reactions
          .where((r) => r.belongsTo(userId))
          .firstOrNull
          ?.emoji;
      final result = await MessageActionMenu.show(
        context,
        bubble: bubble,
        rect: rect,
        isMine: isMine,
        actions: actions(),
        canReact: !message.isRecalled && _canSend(state),
        myReaction: myReaction,
      );
      if (!mounted) return;
      _markSeen();
      final emoji = result?.emoji;
      if (emoji != null) {
        _bloc.add(
          ConversationReactEvent(
            message.id,
            // Chọn lại reaction đang có là bỏ.
            emoji == myReaction ? null : emoji,
            userId: userId,
          ),
        );
      }
      switch (result?.action) {
        case MessageAction.reply:
          _reply(message);
        case MessageAction.copy:
          await _copy(message);
        case MessageAction.pin:
          _bloc.add(ConversationPinEvent(message.id, isPinned: true));
        case MessageAction.unpin:
          _bloc.add(ConversationPinEvent(message.id, isPinned: false));
        case MessageAction.download:
          await _download(message);
        case MessageAction.recall:
          await _confirmAndAdd(
            ConversationRecallEvent(message.id),
            title: 'chatRecallTitle',
            message: 'chatRecallConfirm',
            confirmText: 'chatActionRecall',
          );
        case MessageAction.hide:
          await _confirmAndAdd(
            ConversationHideMessageEvent(message.id),
            title: 'chatDeleteTitle',
            message: 'chatDeleteConfirm',
            confirmText: 'chatActionDelete',
          );
        case null:
      }
    };
  }

  Future<void> _openReactions(
    ChatMessageModel message,
    ConversationState state,
  ) async {
    final myId = state.isTenantSide ? null : _currentUserId;
    await MessageReactionsSheet.show(
      context,
      reactions: message.reactions,
      nameOf: (reaction) {
        if (reaction.belongsTo(myId)) return t('chatYouName');
        if (reaction.isTenant) return ChatFormatter.tenantName(reaction.name);
        if (state.internal != null) {
          return ChatFormatter.internalName(
            reaction.name,
            isOwner: reaction.isOwner,
          );
        }
        return ChatFormatter.sideName(
          reaction.name,
          state.workspace?.name ?? '',
          isOwner: reaction.isOwner,
        );
      },
    );
    if (mounted) _markSeen();
  }

  /// Chỉ để ẩn bớt lựa chọn, server mới là nơi quyết định theo giờ của server.
  bool _isRecallable(ChatMessageModel message) {
    final createdAt = message.createdAt;
    return !message.isRecalled &&
        message.type != ChatMessageType.listing &&
        createdAt != null &&
        DateTime.now().difference(createdAt) < chatRecallWindow;
  }

  Future<void> _confirmAndAdd(
    ConversationEvent event, {
    required String title,
    required String message,
    required String confirmText,
  }) async {
    final confirmed = await AppConfirmDialog.show(
      context,
      title: t(title),
      message: t(message),
      confirmText: t(confirmText),
      isDanger: true,
    );
    if (confirmed == true && mounted) _bloc.add(event);
  }

  Future<void> _copy(ChatMessageModel message) async {
    await Clipboard.setData(
      ClipboardData(text: ChatFormatter.plainText(message)),
    );
    if (mounted) AppNotification.showSuccess(context, t('chatCopied'));
  }

  Future<void> _download(ChatMessageModel message) async {
    setState(() => _isDownloading = true);
    String? error;
    try {
      await (widget.imageSaver ?? ImageSaver()).saveAll([
        for (final image in message.images) image.url,
      ]);
    } on GalException catch (e) {
      error = e.type == GalExceptionType.permissionDenied
          ? 'chatDownloadDenied'
          : 'chatDownloadFailed';
    } catch (_) {
      error = 'chatDownloadFailed';
    }
    if (!mounted) return;
    setState(() => _isDownloading = false);
    if (error != null) {
      AppNotification.showError(context, t(error));
    } else {
      AppNotification.showSuccess(
        context,
        t('chatDownloaded', {'count': '${message.images.length}'}),
      );
    }
  }

  bool _canSendAsWorkspace(WorkspaceConversationDetailModel detail) {
    final workspaceId = detail.workspace.id;
    final permissions = context.read<PermissionCubit>().state;
    return (permissions.byWorkspace[workspaceId]?.isOwner ?? false) ||
        (permissions.can(workspaceId, Perm.chatReply) && detail.isMember);
  }

  void _jumpToFound(ConversationState state) {
    final id = _jumpTargetId;
    if (id == null || !state.messages.any((m) => m.id == id)) return;
    _jumpTargetId = null;
    // Chờ danh sách dựng lại với các tin vừa tải.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _listKey.currentState?.scrollTo(id),
    );
  }

  Widget _buildFinding() {
    return Container(
      color: DefaultColors.background,
      padding: const EdgeInsets.only(left: 16, right: 4),
      child: Row(
        children: [
          const SizedBox.square(
            dimension: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: DefaultColors.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              t('chatFindingMessage'),
              style: const TextStyle(
                fontSize: FontSizes.standard,
                color: DefaultColors.textSecondary,
              ),
            ),
          ),
          TextButton(
            onPressed: () {
              _jumpTargetId = null;
              _bloc.add(const ConversationFindCancelledEvent());
            },
            child: Text(t('cancel')),
          ),
        ],
      ),
    );
  }

  Future<void> _openListing(String listingId) async {
    if (_isOpeningListing) return;
    _isOpeningListing = true;
    try {
      final repository = widget.listingRepository ?? HomeListingRepository();
      await repository.getFeedListingDetail(listingId);
      if (!mounted) return;
      await context.push(
        AppRoutes.listingDetail,
        extra: <String, dynamic>{'listingId': listingId},
      );
      if (mounted) _markSeen();
    } on NotFoundException {
      if (mounted) {
        AppNotification.showWarning(context, t('chatListingUnavailable'));
      }
    } on ApiException catch (e) {
      if (mounted) AppNotification.showError(context, e.message);
    } finally {
      _isOpeningListing = false;
    }
  }

  Future<void> _openImage(ChatImageModel image) async {
    await AppImagePicker.showImagePreview(context, imageUrl: image.url);
    if (mounted) _markSeen();
  }

  Future<void> _openMembers(WorkspaceConversationDetailModel detail) async {
    final permissions = context.read<PermissionCubit>().state;
    final result = await ConversationMembersSheet.show(
      context,
      detail: detail,
      canRemove:
          permissions.byWorkspace[detail.workspace.id]?.isOwner ?? false,
    );
    if (result == null || !mounted) return;

    final member = result.removed;
    final confirmed = await AppConfirmDialog.show(
      context,
      title: t(member != null ? 'chatRemoveMember' : 'chatLeave'),
      message: member != null
          ? t('chatRemoveMemberConfirm', {
              'name': ChatFormatter.memberName(member.name),
            })
          : t('chatLeaveConfirm'),
      confirmText: t('confirm'),
      isDanger: true,
    );
    if (confirmed != true || !mounted) return;
    _bloc.add(
      member != null
          ? ConversationRemoveMemberEvent(member.userId)
          : const ConversationLeaveEvent(),
    );
  }

  Widget _buildAvatar(ChatWorkspaceModel workspace, double size) {
    return AppAvatar(
      iconKey: workspace.icon,
      colorHex: workspace.color,
      fallbackIcon: Icons.apartment_rounded,
      size: size,
    );
  }

  Widget _buildMessage(
    ChatMessageModel message,
    ChatWorkspaceModel workspace,
    ConversationState state,
  ) {
    if (message.type == ChatMessageType.system) {
      return _buildSystemMessage(
        message,
        ChatFormatter.systemText(message, workspace.name),
      );
    }
    final isMine = message.senderRole == ChatSenderRole.tenant;
    final listing = message.listing;
    return MessageBubble(
      isMine: isMine,
      content: message.content,
      mentions: message.mentions,
      listing: listing,
      images: [
        for (final image in message.images) NetworkImage(image.thumbnailUrl),
      ],
      senderName: isMine
          ? null
          : ChatFormatter.senderName(message, workspace.name),
      isOwner: message.senderRole == ChatSenderRole.landlord,
      isRecalled: message.isRecalled,
      reactions: [for (final r in message.reactions) r.emoji],
      onReactionsTap: () => _openReactions(message, state),
      avatar: isMine ? null : _buildAvatar(workspace, 32),
      caption: _buildCaption(message, state, isMine: isMine),
      onListingTap: listing != null
          ? () => _openListing(listing.listingId)
          : null,
      onImageTap: (index) => _openImage(message.images[index]),
      quote: _buildQuote(message.replyTo, state),
      onReply: _replyAction(message, state),
      onLongPress: _menuAction(message, state, isMine: isMine),
    );
  }

  Widget _buildWorkspaceSideMessage(
    ChatMessageModel message,
    WorkspaceConversationDetailModel detail,
    ConversationState state,
  ) {
    if (message.type == ChatMessageType.system) {
      return _buildSystemMessage(
        message,
        ChatFormatter.workspaceSystemText(message),
      );
    }
    final isTenant = message.senderRole == ChatSenderRole.tenant;
    final isMine = !isTenant && message.senderId == _currentUserId;
    final listing = message.listing;
    final tenantName = ChatFormatter.tenantName(detail.tenant.name);

    return MessageBubble(
      isMine: isMine,
      content: message.content,
      mentions: message.mentions,
      listing: listing,
      images: [
        for (final image in message.images) NetworkImage(image.thumbnailUrl),
      ],
      senderName: isMine
          ? null
          : isTenant
          ? tenantName
          : ChatFormatter.senderName(message, detail.workspace.name),
      isOwner: !isMine && message.senderRole == ChatSenderRole.landlord,
      isInternal: message.isInternal,
      isRecalled: message.isRecalled,
      reactions: [for (final r in message.reactions) r.emoji],
      onReactionsTap: () => _openReactions(message, state),
      avatar: isMine
          ? null
          : isTenant
          ? AppAvatar(
              imageUrl: detail.tenant.avatarUrl,
              initials: tenantName.characters.first,
              size: 32,
            )
          : _buildAvatar(detail.workspace, 32),
      caption: _buildCaption(message, state, isMine: isMine),
      onListingTap: listing != null
          ? () => _openListing(listing.listingId)
          : null,
      onImageTap: (index) => _openImage(message.images[index]),
      quote: _buildQuote(message.replyTo, state),
      onReply: _replyAction(message, state),
      onLongPress: _menuAction(message, state, isMine: isMine),
    );
  }

  Widget _buildInternalMessage(
    ChatMessageModel message,
    InternalConversationModel internal,
    ConversationState state,
  ) {
    if (message.type == ChatMessageType.system) {
      return _buildSystemMessage(
        message,
        ChatFormatter.workspaceSystemText(message),
      );
    }
    final isMine = message.senderId == _currentUserId;
    final name = _internalSenderName(message);
    // Cuộc 1-1 đã có tên người kia trên đầu màn.
    final showSender = !isMine && internal.isGroup;

    return MessageBubble(
      isMine: isMine,
      content: message.content,
      mentions: message.mentions,
      images: [
        for (final image in message.images) NetworkImage(image.thumbnailUrl),
      ],
      senderName: showSender ? name : null,
      isOwner: showSender && message.senderRole == ChatSenderRole.landlord,
      isRecalled: message.isRecalled,
      reactions: [for (final r in message.reactions) r.emoji],
      onReactionsTap: () => _openReactions(message, state),
      avatar: isMine
          ? null
          : InternalChatAvatar(
              name: name,
              imageUrl: internal.memberOf(message.senderId)?.avatarUrl,
              size: 32,
            ),
      caption: _buildCaption(message, state, isMine: isMine),
      onImageTap: (index) => _openImage(message.images[index]),
      quote: _buildQuote(message.replyTo, state),
      onReply: _replyAction(message, state),
      onLongPress: _menuAction(message, state, isMine: isMine),
    );
  }

  /// Giờ gửi, kèm "Đã xem" ở tin mới nhất của mình mà từng người đã đọc.
  String? _buildCaption(
    ChatMessageModel message,
    ConversationState state, {
    required bool isMine,
  }) {
    final time = FunctionHelper.formatTimeOrDate(
      message.createdAt,
      otherDayPattern: 'dd/MM/yyyy HH:mm',
    );
    final seen = isMine ? _seenLabel(message, state) : null;
    return seen == null ? time : [?time, seen].join(' · ');
  }

  String? _seenLabel(ChatMessageModel message, ConversationState state) {
    final userId = state.isTenantSide ? null : _currentUserId;
    bool isMine(ChatMessageModel m) => state.isTenantSide
        ? m.senderRole == ChatSenderRole.tenant
        : m.senderId == userId;
    final readers = state.reads.where((read) {
      if (read.userId == userId) return false;
      final lastSeen = state.messages
          .where(
            (m) =>
                m.seq <= read.seq &&
                m.type != ChatMessageType.system &&
                !m.isRecalled &&
                // Khách không thấy ghi chú nội bộ.
                !m.isInternal &&
                isMine(m),
          )
          .firstOrNull;
      return lastSeen?.id == message.id;
    }).toList();
    if (readers.isEmpty) return null;

    if (state.internal?.isGroup != true) return t('chatSeen');
    final names = [for (final r in readers) ChatFormatter.memberName(r.name)];
    return names.length > 2
        ? t('chatSeenByMany', {
            'name': names.first,
            'count': '${names.length - 1}',
          })
        : t('chatSeenBy', {'names': names.join(', ')});
  }

  /// Dòng "đang nhập" phía trên ô nhập.
  Widget? _buildTyping(ConversationState state) {
    final userId = state.isTenantSide ? null : _currentUserId;
    final typing = state.typing.where((t) => t.userId != userId).toList();
    if (typing.isEmpty) return null;

    final first = typing.first;
    final isOwner = first.senderRole == ChatSenderRole.landlord;
    final name = first.senderRole == ChatSenderRole.tenant
        ? ChatFormatter.tenantName(first.name)
        : state.isTenantSide
        ? ChatFormatter.sideName(
            first.name,
            state.workspace?.name ?? '',
            isOwner: isOwner,
          )
        : ChatFormatter.internalName(first.name, isOwner: isOwner);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          typing.length == 1
              ? t('chatTyping', {'name': name})
              : t('chatTypingMany', {
                  'name': name,
                  'count': '${typing.length - 1}',
                }),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: FontSizes.small,
            fontStyle: FontStyle.italic,
            color: DefaultColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildPending(PendingMessage message, ConversationState state) {
    return MessageBubble(
      isMine: true,
      content: message.content.isEmpty ? null : message.content,
      mentions: message.mentions,
      listing: message.listing,
      images: [for (final image in message.images) FileImage(image)],
      quote: _buildQuote(message.replyTo, state),
      isInternal: message.isInternal,
      caption: t('chatSending'),
      error: message.error,
      onRetry: () => _bloc.add(ConversationRetryEvent(message.clientId)),
    );
  }

  Widget _buildMessages(ConversationState state, ChatWorkspaceModel workspace) {
    final messages = state.messages;
    final pending = state.pending;
    final internal = state.internal;
    if (messages.isEmpty && pending.isEmpty) {
      final partner = internal?.partnerOf(_currentUserId);
      return AppEmptyState(
        illustration: internal == null
            ? _buildAvatar(workspace, 88)
            : InternalChatAvatar.of(internal, partner, size: 88),
        title: t('chatStart', {
          'name': internal == null
              ? workspace.name
              : partner?.displayName ?? t('chatInternalGroup'),
        }),
      );
    }

    return ChatMessageList(
      key: _listKey,
      ids: [
        for (final message in pending.reversed) message.clientId,
        for (final message in messages) message.id,
      ],
      isLoadingMore: state.isLoadingMore,
      onLoadMore: () => _bloc.add(const ConversationLoadMoreEvent()),
      itemBuilder: (context, index) {
        if (index < pending.length) {
          return _buildPending(pending[pending.length - 1 - index], state);
        }
        final message = messages[index - pending.length];
        if (internal != null) {
          return _buildInternalMessage(message, internal, state);
        }
        final detail = state.detail;
        return detail == null
            ? _buildMessage(message, workspace, state)
            : _buildWorkspaceSideMessage(message, detail, state);
      },
    );
  }

  /// Thanh dưới cùng phía khu trọ: ô nhập, nút Tham gia hoặc dòng chỉ xem.
  Widget _buildWorkspaceBottomBar(
    WorkspaceConversationDetailModel detail,
    ConversationState state,
  ) {
    final permissions = context.watch<PermissionCubit>().state;
    final canReply = permissions.can(detail.workspace.id, Perm.chatReply);

    if (_canSendAsWorkspace(detail)) {
      return WorkspaceComposer(
        isNoteMode: _isNoteMode,
        onModeChanged: (isNote) => setState(() => _isNoteMode = isNote),
        onSend: _send,
      onTyping: () => _bloc.add(const ConversationTypingEvent()),
        loadMentionables: _bloc.getMentionables,
        replyQuote: _buildReplyingQuote(state),
        noteQuote: _buildReplyingQuote(state, isNote: true),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: DefaultColors.divider)),
      ),
      child: canReply
          ? AppButton(
              text: t('chatJoin'),
              onPressed: () => _bloc.add(const ConversationJoinEvent()),
            )
          : Text(
              t('chatViewOnly'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: FontSizes.standard,
                color: DefaultColors.textSecondary,
              ),
            ),
    );
  }

  /// Thanh dưới cùng của chat nội bộ: ô nhập, hoặc lý do không nhắn được.
  Widget _buildInternalBottomBar(
    InternalConversationModel internal,
    ConversationState state,
  ) {
    if (!internal.canSend) {
      final partner = internal.partnerOf(_currentUserId);
      return Padding(
        padding: const EdgeInsets.all(12),
        child: AppBanner(
          type: AppBannerType.warning,
          title: t('chatInternalReadOnly', {
            'name': partner?.displayName ?? t('chatStaff'),
          }),
        ),
      );
    }
    return ChatComposer(
      onSend: _send,
      onTyping: () => _bloc.add(const ConversationTypingEvent()),
      replyQuote: _buildReplyingQuote(state),
      loadMentionables: internal.isGroup ? _bloc.getMentionables : null,
    );
  }

  Widget _buildInternalTitle(InternalConversationModel internal) {
    final partner = internal.partnerOf(_currentUserId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTitleText(
          internal.isGroup
              ? t('chatInternalGroup')
              : partner?.displayName ?? t('chatStaff'),
        ),
        Text(
          [?partner?.roleLabel, internal.workspace.name].join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: DefaultColors.textSecondary,
            fontSize: FontSizes.small,
          ),
        ),
      ],
    );
  }

  Widget _buildTitleText(String title) {
    return Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(
        color: DefaultColors.primary,
        fontSize: FontSizes.medium,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  Widget _buildBody(ConversationState state) {
    if (state.status == ConversationStatus.failure) {
      return AppEmptyState(
        icon: Icons.error_outline_rounded,
        iconColor: DefaultColors.danger,
        title: state.errorMessage ?? t('errors.unexpected'),
        action: SizedBox(
          width: 140,
          child: AppButton(
            text: t('retry'),
            type: AppButtonType.outline,
            onPressed: () => _bloc.add(const ConversationLoadEvent()),
          ),
        ),
      );
    }

    final workspace = state.workspace;
    if (state.status == ConversationStatus.loading || workspace == null) {
      return const Center(
        child: CircularProgressIndicator(color: DefaultColors.primary),
      );
    }

    final detail = state.detail;
    final internal = state.internal;
    return Column(
      children: [
        if (workspace.isDeleted)
          Padding(
            padding: const EdgeInsets.all(12),
            child: AppBanner(
              type: AppBannerType.warning,
              title: t('chatWorkspaceInactive'),
            ),
          ),
        if (state.pins.isNotEmpty)
          PinnedBar(
            pins: state.pins,
            onOpen: _jumpTo,
            onShowAll: () => _openPins(state),
          ),
        if (state.findingId != null) _buildFinding(),
        Expanded(child: _buildMessages(state, workspace)),
        ?_buildTyping(state),
        if (internal != null)
          _buildInternalBottomBar(internal, state)
        else if (detail != null)
          // Đổi quyền trả lời làm đổi tư cách thành viên của người đang xem.
          BlocListener<PermissionCubit, PermissionState>(
            listener: (context, _) =>
                _bloc.add(const ConversationHeaderRefreshEvent()),
            child: _buildWorkspaceBottomBar(detail, state),
          )
        else if (!workspace.isDeleted)
          ChatComposer(
            onSend: _send,
      onTyping: () => _bloc.add(const ConversationTypingEvent()),
            attachedListing: state.attachedListing,
            replyQuote: _buildReplyingQuote(state),
            // Tin đầu tiên luôn kèm thẻ tin đăng nên chưa cho bỏ.
            onRemoveListing: state.conversationId != null
                ? () => _bloc.add(const ConversationListingRemovedEvent())
                : null,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ConversationBloc, ConversationState>(
      listenWhen: (previous, current) =>
          current.status == ConversationStatus.loaded &&
          (previous.status != current.status ||
              previous.messages.firstOrNull?.seq !=
                  current.messages.firstOrNull?.seq),
      listener: (context, state) => _markSeen(),
      builder: (context, state) => PopScope(
        canPop: !state.pending.any((message) => message.isFailed),
        onPopInvokedWithResult: (didPop, _) {
          // Bảng emoji của ô nhập cũng chặn thoát, khi đó không cần hỏi.
          final hasFailed = state.pending.any((message) => message.isFailed);
          if (!didPop && hasFailed) _confirmLeave();
        },
        child: Scaffold(
          backgroundColor: DefaultColors.white,
          appBar: AppBar(
            backgroundColor: DefaultColors.white,
            elevation: 0,
            leading: IconButton(
              icon: const Icon(
                Icons.arrow_back_ios_new,
                color: DefaultColors.primary,
                size: 20,
              ),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            titleSpacing: 0,
            title: state.internal != null
                ? _buildInternalTitle(state.internal!)
                : _buildTitleText(
                    state.detail != null
                        ? ChatFormatter.tenantName(state.detail!.tenant.name)
                        : state.workspace?.name ?? t('navMessages'),
                  ),
            actions: [
              if (state.detail != null)
                IconButton(
                  icon: const Icon(
                    Icons.group_outlined,
                    color: DefaultColors.primary,
                  ),
                  tooltip: t('chatMembers'),
                  onPressed: () async {
                    await _openMembers(state.detail!);
                    // Tin đến lúc bảng đang che màn chat chưa được tính là đã đọc.
                    if (mounted) _markSeen();
                  },
                ),
            ],
          ),
          body: BlocListener<ConversationBloc, ConversationState>(
            listenWhen: (previous, current) =>
                (previous.isSubmitting && !current.isSubmitting) ||
                (previous.findingId != null && current.findingId == null) ||
                (previous.actionError == null && current.actionError != null),
            listener: (context, state) {
              final error = state.actionError;
              if (error != null) AppNotification.showError(context, error);
              if (state.findingId == null) _jumpToFound(state);
            },
            child: LoadingOverlay(
              isLoading: state.isSubmitting || _isDownloading,
              child: SafeArea(child: _buildBody(state)),
            ),
          ),
        ),
      ),
    );
  }
}
