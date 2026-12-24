import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/filter/app_search_app_bar.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/chat/chat_formatter.dart';
import 'package:roomee/features/chat/data/chat_repository.dart';
import 'package:roomee/core/models/conversation_model.dart';
import 'package:roomee/features/chat/presentation/bloc/conversation_list_bloc.dart';
import 'package:roomee/features/chat/presentation/widgets/conversation_list_view.dart';
import 'package:roomee/features/chat/presentation/widgets/conversation_tile.dart';
import 'package:roomee/utils/function_helper.dart';

/// Danh sách cuộc trò chuyện của một khu trọ.
class ConversationListScreen extends StatefulWidget {
  final String workspaceId;
  final String? workspaceName;
  final ConversationFilter initialFilter;
  final IChatRepository? repository;

  const ConversationListScreen({
    super.key,
    required this.workspaceId,
    this.workspaceName,
    this.initialFilter = ConversationFilter.all,
    this.repository,
  });

  @override
  State<ConversationListScreen> createState() => _ConversationListScreenState();
}

class _ConversationListScreenState extends State<ConversationListScreen> {
  late final IChatRepository _repository;
  late final ConversationListBloc<WorkspaceConversationModel> _bloc;
  late ConversationFilter _filter = widget.initialFilter;
  String _search = '';

  Map<String, dynamic> get _query => {
    'filter': _filter.name,
    if (_search.isNotEmpty) 'search': _search,
  };

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? ChatRepository();
    _bloc = ConversationListBloc<WorkspaceConversationModel>(
      fetchPage: (query) => _repository.getWorkspaceConversations(
        widget.workspaceId,
        queryParameters: query,
      ),
      getId: (conversation) => conversation.id,
      onLocalChange: _repository.onLocalChange,
      shouldHandle: (event) => event.workspaceId == widget.workspaceId,
      query: _query,
      realtimeClient: realtimeClientOf(context),
    )..add(const ConversationListLoadEvent());
  }

  @override
  void dispose() {
    _bloc.close();
    super.dispose();
  }

  void _onFilterChanged(ConversationFilter filter) {
    if (filter == _filter) return;
    setState(() => _filter = filter);
    _bloc.add(ConversationListLoadEvent(query: _query));
  }

  void _onSearchChanged(String search) {
    if (search == _search) return;
    setState(() => _search = search);
    _bloc.add(ConversationListLoadEvent(query: _query));
  }

  Widget _buildFilters() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        spacing: 8,
        children: [
          for (final filter in ConversationFilter.values)
            ChoiceChip(
              label: Text(
                t(filter.labelKey),
                style: TextStyle(
                  fontSize: FontSizes.small,
                  fontWeight: FontWeight.w600,
                  color: filter == _filter
                      ? DefaultColors.white
                      : DefaultColors.textPrimary,
                ),
              ),
              selected: filter == _filter,
              showCheckmark: false,
              selectedColor: DefaultColors.primary,
              backgroundColor: DefaultColors.background,
              side: BorderSide(
                color: filter == _filter
                    ? DefaultColors.primary
                    : DefaultColors.border,
              ),
              onSelected: (_) => _onFilterChanged(filter),
            ),
        ],
      ),
    );
  }

  Widget _buildTile(WorkspaceConversationModel conversation) {
    final authState = context.read<AuthBloc>().state;
    final currentUserId = authState is Authenticated
        ? authState.user?.id
        : null;
    final name = ChatFormatter.tenantName(conversation.tenant.name);
    return ConversationTile(
      avatar: AppAvatar(
        imageUrl: conversation.tenant.avatarUrl,
        initials: name.characters.first,
        size: 48,
      ),
      title: name,
      preview: ChatFormatter.workspacePreview(
        conversation.lastMessage,
        currentUserId,
      ),
      time: FunctionHelper.formatTimeOrDate(
        conversation.lastMessage?.createdAt,
      ),
      isUnread: conversation.unreadCount > 0,
      isAwaitingReply: conversation.awaitingReply,
      isMentioned: conversation.mentionedMe,
      isPinned: conversation.isPinned,
      onTap: () => context.push(
        AppRoutes.conversation,
        extra: <String, dynamic>{
          'conversationId': conversation.id,
          'workspaceId': widget.workspaceId,
        },
      ),
      onPinChanged: (isPinned) => _repository.setConversationPinned(
        conversation.id,
        isPinned: isPinned,
        workspaceId: widget.workspaceId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isFiltered = _search.isNotEmpty || _filter != ConversationFilter.all;
    return Scaffold(
      backgroundColor: DefaultColors.white,
      appBar: AppSearchAppBar(
        title: widget.workspaceName ?? t('navMessages'),
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new,
            color: DefaultColors.primary,
            size: 20,
          ),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        searchHint: t('chatSearchHint'),
        onSearchChanged: _onSearchChanged,
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildFilters(),
          Expanded(
            child: BlocProvider.value(
              value: _bloc,
              child: ConversationListView<WorkspaceConversationModel>(
                itemBuilder: _buildTile,
                empty: AppEmptyState(
                  icon: isFiltered
                      ? Icons.search_off_rounded
                      : Icons.chat_bubble_outline_rounded,
                  title: t(
                    isFiltered
                        ? 'chatSearchEmpty'
                        : 'chatWorkspaceConversationEmpty',
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
