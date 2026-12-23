import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/permission/permission_cubit.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/chat/data/chat_repository.dart';
import 'package:roomee/core/models/conversation_model.dart';
import 'package:roomee/features/chat/presentation/bloc/chat_workspace_summary_cubit.dart';
import 'package:roomee/features/chat/presentation/widgets/chat_workspace_card.dart';
import 'package:roomee/utils/function_helper.dart';

/// Tab Nhắn tin phía khu trọ (nằm trong Scaffold của màn chính).
class ChatWorkspaceListScreen extends StatefulWidget {
  final IChatRepository? repository;

  const ChatWorkspaceListScreen({super.key, this.repository});

  @override
  State<ChatWorkspaceListScreen> createState() =>
      _ChatWorkspaceListScreenState();
}

class _ChatWorkspaceListScreenState extends State<ChatWorkspaceListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _search = '';
  ConversationFilter _filter = ConversationFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _open(
    BuildContext context,
    ChatWorkspaceModel workspace,
    ConversationFilter filter,
  ) {
    context.push(
      AppRoutes.chatWorkspaceConversations,
      extra: <String, dynamic>{
        'workspaceId': workspace.id,
        'workspaceName': workspace.name,
        'filter': filter,
      },
    );
  }

  bool _matchesSearch(ChatWorkspaceSummaryModel item) {
    final query = FunctionHelper.stripDiacritics(
      _search.trim().toLowerCase(),
    );
    if (query.isEmpty) return true;
    final name = FunctionHelper.stripDiacritics(
      item.workspace.name.toLowerCase(),
    );
    final code = item.workspace.code.toLowerCase();
    return name.contains(query) || code.contains(query);
  }

  bool _matchesFilter(ChatWorkspaceSummaryModel item) {
    return switch (_filter) {
      ConversationFilter.all => true,
      ConversationFilter.unread => item.unread > 0,
      ConversationFilter.mentioned => item.mentioned > 0,
      ConversationFilter.awaiting => item.awaiting > 0,
    };
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppTextField(
            controller: _searchController,
            hintText: t('chatWorkspaceSearchHint'),
            textInputAction: TextInputAction.search,
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: DefaultColors.textSecondary,
            ),
            suffixIcon: _search.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(
                      Icons.clear_rounded,
                      size: 20,
                      color: DefaultColors.textSecondary,
                    ),
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _search = '');
                    },
                  ),
            onChanged: (value) => setState(() => _search = value),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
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
                    onSelected: (_) => setState(() => _filter = filter),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, ChatWorkspaceSummaryState state) {
    final cubit = context.read<ChatWorkspaceSummaryCubit>();
    if (state.error != null) {
      return AppEmptyState(
        icon: Icons.error_outline_rounded,
        iconColor: DefaultColors.danger,
        title: state.error!,
        action: SizedBox(
          width: 140,
          child: AppButton(
            text: t('retry'),
            type: AppButtonType.outline,
            onPressed: cubit.load,
          ),
        ),
      );
    }

    final items = state.items;
    if (items == null) {
      return const Center(
        child: CircularProgressIndicator(color: DefaultColors.primary),
      );
    }

    final authState = context.read<AuthBloc>().state;
    final currentUserId = authState is Authenticated
        ? authState.user?.id
        : null;
    final isFiltered = _search.trim().isNotEmpty || _filter != ConversationFilter.all;
    final visible = items
        .where((item) => _matchesSearch(item) && _matchesFilter(item))
        .toList();

    return RefreshIndicator(
      onRefresh: cubit.load,
      color: DefaultColors.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 8, bottom: 16),
        children: [
          if (items.isNotEmpty) _buildHeader(),
          if (items.isEmpty)
            AppEmptyState(
              icon: Icons.chat_bubble_outline_rounded,
              title: t('chatWorkspaceEmpty'),
            )
          else if (visible.isEmpty)
            AppEmptyState(
              icon: Icons.search_off_rounded,
              title: t(isFiltered ? 'chatSearchEmpty' : 'chatWorkspaceEmpty'),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  for (final item in visible)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: ChatWorkspaceCard(
                        summary: item,
                        currentUserId: currentUserId,
                        onOpen: (filter) =>
                            _open(context, item.workspace, filter),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Dịch lại khi đổi ngôn ngữ lúc tab đang được giữ trong IndexedStack.
    Localizations.localeOf(context);
    return BlocProvider<ChatWorkspaceSummaryCubit>(
      create: (context) => ChatWorkspaceSummaryCubit(
        repository: widget.repository,
        realtimeClient: realtimeClientOf(context),
      )..load(),
      // Được thêm hoặc mất quyền ở một khu trọ thì danh sách thay đổi theo.
      child: BlocListener<PermissionCubit, PermissionState>(
        listener: (context, _) =>
            context.read<ChatWorkspaceSummaryCubit>().load(),
        child:
            BlocBuilder<ChatWorkspaceSummaryCubit, ChatWorkspaceSummaryState>(
              builder: _buildBody,
            ),
      ),
    );
  }
}
