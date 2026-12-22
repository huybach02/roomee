import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/features/chat/chat_formatter.dart';
import 'package:roomee/features/chat/data/chat_repository.dart';
import 'package:roomee/features/chat/data/models/conversation_model.dart';
import 'package:roomee/features/chat/presentation/bloc/tenant_conversation_list_bloc.dart';
import 'package:roomee/features/chat/presentation/widgets/conversation_tile.dart';
import 'package:roomee/utils/function_helper.dart';

/// Tab Nhắn tin của người thuê (nằm trong Scaffold của màn chính).
class TenantConversationListScreen extends StatelessWidget {
  final IChatRepository? repository;

  const TenantConversationListScreen({super.key, this.repository});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<TenantConversationListBloc>(
      create: (context) => TenantConversationListBloc(
        repository: repository,
        realtimeClient: realtimeClientOf(context),
      )..add(const TenantConversationListLoadEvent()),
      child: const _ConversationListView(),
    );
  }
}

class _ConversationListView extends StatefulWidget {
  const _ConversationListView();

  @override
  State<_ConversationListView> createState() => _ConversationListViewState();
}

class _ConversationListViewState extends State<_ConversationListView> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _load() {
    context.read<TenantConversationListBloc>().add(
      const TenantConversationListLoadEvent(),
    );
  }

  void _onScroll() {
    if (_scrollController.position.extentAfter <= 200) {
      context.read<TenantConversationListBloc>().add(
        const TenantConversationListLoadMoreEvent(),
      );
    }
  }

  Widget _buildTile(TenantConversationModel conversation) {
    final workspace = conversation.workspace;
    return ConversationTile(
      avatar: AppAvatar(
        iconKey: workspace.icon,
        colorHex: workspace.color,
        fallbackIcon: Icons.apartment_rounded,
        size: 48,
      ),
      title: workspace.name,
      preview: ChatFormatter.preview(conversation.lastMessage, workspace.name),
      time: FunctionHelper.formatTimeOrDate(conversation.lastMessage?.createdAt),
      isUnread: conversation.unreadCount > 0,
      isDimmed: workspace.isDeleted,
      onTap: () => context.push(
        AppRoutes.conversation,
        extra: <String, dynamic>{'conversationId': conversation.id},
      ),
    );
  }

  Widget _buildList(TenantConversationListLoaded state) {
    final conversations = state.conversations;
    return RefreshIndicator(
      onRefresh: () async => _load(),
      color: DefaultColors.primary,
      child: conversations.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                AppEmptyState(
                  icon: Icons.chat_bubble_outline_rounded,
                  title: t('chatEmpty'),
                  subtitle: t('chatEmptyHint'),
                ),
              ],
            )
          : ListView.separated(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: conversations.length + (state.isLoadingMore ? 1 : 0),
              separatorBuilder: (_, _) =>
                  const Divider(height: 1, color: DefaultColors.divider),
              itemBuilder: (context, index) => index < conversations.length
                  ? _buildTile(conversations[index])
                  : const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: DefaultColors.primary,
                        ),
                      ),
                    ),
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Dịch lại khi đổi ngôn ngữ lúc tab đang được giữ trong IndexedStack.
    Localizations.localeOf(context);
    return BlocBuilder<TenantConversationListBloc, TenantConversationListState>(
      builder: (context, state) {
        if (state is TenantConversationListLoaded) return _buildList(state);
        if (state is TenantConversationListFailure) {
          return AppEmptyState(
            icon: Icons.error_outline_rounded,
            iconColor: DefaultColors.danger,
            title: state.message,
            action: SizedBox(
              width: 140,
              child: AppButton(
                text: t('retry'),
                type: AppButtonType.outline,
                onPressed: _load,
              ),
            ),
          );
        }
        return const Center(
          child: CircularProgressIndicator(color: DefaultColors.primary),
        );
      },
    );
  }
}
