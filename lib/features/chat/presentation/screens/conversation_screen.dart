import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_banner.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/features/chat/chat_formatter.dart';
import 'package:roomee/features/chat/data/models/chat_message_model.dart';
import 'package:roomee/features/chat/data/models/conversation_model.dart';
import 'package:roomee/features/chat/presentation/bloc/conversation_bloc.dart';
import 'package:roomee/features/chat/presentation/widgets/chat_composer.dart';
import 'package:roomee/features/chat/presentation/widgets/message_bubble.dart';
import 'package:roomee/features/chat/presentation/widgets/system_message_tile.dart';
import 'package:roomee/features/home/data/home_listing_repository.dart';
import 'package:roomee/utils/function_helper.dart';

class ConversationScreen extends StatefulWidget {
  final IHomeListingRepository? listingRepository;

  const ConversationScreen({super.key, this.listingRepository});

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen>
    with WidgetsBindingObserver {
  final ScrollController _scrollController = ScrollController();
  bool _isOpeningListing = false;

  ConversationBloc get _bloc => context.read<ConversationBloc>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController.addListener(_onScroll);
    _bloc.add(const ConversationLoadEvent());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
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

  void _onScroll() {
    // Danh sách đảo ngược nên phần còn lại phía sau là các tin cũ hơn.
    if (_scrollController.position.extentAfter <= 200) {
      _bloc.add(const ConversationLoadMoreEvent());
    }
  }

  void _send(String content) {
    _bloc.add(ConversationSendEvent(content));
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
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

  Widget _buildAvatar(ChatWorkspaceModel workspace, double size) {
    return AppAvatar(
      iconKey: workspace.icon,
      colorHex: workspace.color,
      fallbackIcon: Icons.apartment_rounded,
      size: size,
    );
  }

  Widget _buildMessage(ChatMessageModel message, ChatWorkspaceModel workspace) {
    if (message.type == ChatMessageType.system) {
      return SystemMessageTile(
        text: ChatFormatter.systemText(message, workspace.name),
      );
    }
    final isMine = message.senderRole == ChatSenderRole.tenant;
    final listing = message.listing;
    return MessageBubble(
      isMine: isMine,
      content: message.content,
      listing: listing,
      senderName: isMine
          ? null
          : ChatFormatter.senderName(message, workspace.name),
      isOwner: message.senderRole == ChatSenderRole.landlord,
      avatar: isMine ? null : _buildAvatar(workspace, 32),
      caption: FunctionHelper.formatTimeOrDate(
        message.createdAt,
        otherDayPattern: 'dd/MM/yyyy HH:mm',
      ),
      onListingTap: listing != null
          ? () => _openListing(listing.listingId)
          : null,
    );
  }

  Widget _buildPending(PendingMessage message) {
    return MessageBubble(
      isMine: true,
      content: message.content,
      listing: message.listing,
      caption: t('chatSending'),
      error: message.error,
      onRetry: () => _bloc.add(ConversationRetryEvent(message.clientId)),
    );
  }

  Widget _buildMessages(ConversationState state, ChatWorkspaceModel workspace) {
    final messages = state.messages;
    final pending = state.pending;
    if (messages.isEmpty && pending.isEmpty) {
      return AppEmptyState(
        illustration: _buildAvatar(workspace, 88),
        title: t('chatStart', {'name': workspace.name}),
      );
    }

    final count = pending.length + messages.length;
    return ListView.builder(
      controller: _scrollController,
      reverse: true,
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: count + (state.isLoadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        if (index < pending.length) {
          return _buildPending(pending[pending.length - 1 - index]);
        }
        if (index < count) {
          return _buildMessage(messages[index - pending.length], workspace);
        }
        return const Padding(
          padding: EdgeInsets.all(16),
          child: Center(
            child: CircularProgressIndicator(color: DefaultColors.primary),
          ),
        );
      },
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
        Expanded(child: _buildMessages(state, workspace)),
        if (!workspace.isDeleted)
          ChatComposer(
            onSend: _send,
            attachedListing: state.attachedListing,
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
      builder: (context, state) => Scaffold(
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
          title: Text(
            state.workspace?.name ?? t('navMessages'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: DefaultColors.primary,
              fontSize: FontSizes.medium,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: SafeArea(child: _buildBody(state)),
      ),
    );
  }
}
