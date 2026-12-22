import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/permission/permission_cubit.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/features/chat/data/chat_repository.dart';
import 'package:roomee/features/chat/data/models/conversation_model.dart';
import 'package:roomee/features/chat/presentation/bloc/chat_workspace_summary_cubit.dart';
import 'package:roomee/features/chat/presentation/widgets/chat_workspace_card.dart';

/// Tab Nhắn tin phía khu trọ (nằm trong Scaffold của màn chính).
class ChatWorkspaceListScreen extends StatelessWidget {
  final IChatRepository? repository;

  const ChatWorkspaceListScreen({super.key, this.repository});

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

    return RefreshIndicator(
      onRefresh: cubit.load,
      color: DefaultColors.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          if (items.isEmpty)
            AppEmptyState(
              icon: Icons.chat_bubble_outline_rounded,
              title: t('chatWorkspaceEmpty'),
            ),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ChatWorkspaceCard(
                summary: item,
                onOpen: (filter) => _open(context, item.workspace, filter),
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
        repository: repository,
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
