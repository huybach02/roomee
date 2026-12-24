import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/features/chat/chat_formatter.dart';
import 'package:roomee/features/chat/data/chat_repository.dart';
import 'package:roomee/core/models/conversation_model.dart';
import 'package:roomee/features/chat/presentation/bloc/conversation_list_bloc.dart';
import 'package:roomee/features/chat/presentation/widgets/conversation_list_view.dart';
import 'package:roomee/features/chat/presentation/widgets/conversation_tile.dart';
import 'package:roomee/utils/function_helper.dart';

/// Tab Nhắn tin của người thuê (nằm trong Scaffold của màn chính).
class TenantConversationListScreen extends StatelessWidget {
  final IChatRepository? repository;

  const TenantConversationListScreen({super.key, this.repository});

  Widget _buildTile(
    BuildContext context,
    TenantConversationModel conversation,
  ) {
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
      time: FunctionHelper.formatTimeOrDate(
        conversation.lastMessage?.createdAt,
      ),
      isUnread: conversation.unreadCount > 0,
      isPinned: conversation.isPinned,
      isDimmed: workspace.isDeleted,
      onTap: () => context.push(
        AppRoutes.conversation,
        extra: <String, dynamic>{'conversationId': conversation.id},
      ),
      onPinChanged: (isPinned) => (repository ?? ChatRepository())
          .setConversationPinned(conversation.id, isPinned: isPinned),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Dịch lại khi đổi ngôn ngữ lúc tab đang được giữ trong IndexedStack.
    Localizations.localeOf(context);
    return BlocProvider<ConversationListBloc<TenantConversationModel>>(
      create: (context) {
        final repository = this.repository ?? ChatRepository();
        return ConversationListBloc<TenantConversationModel>(
          fetchPage: (query) =>
              repository.getConversations(queryParameters: query),
          getId: (conversation) => conversation.id,
          onLocalChange: repository.onLocalChange,
          realtimeClient: realtimeClientOf(context),
        )..add(const ConversationListLoadEvent());
      },
      child: ConversationListView<TenantConversationModel>(
        itemBuilder: (conversation) => _buildTile(context, conversation),
        empty: AppEmptyState(
          icon: Icons.chat_bubble_outline_rounded,
          title: t('chatEmpty'),
          subtitle: t('chatEmptyHint'),
        ),
      ),
    );
  }
}
