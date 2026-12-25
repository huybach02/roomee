import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/internal_chat_model.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/screens/loading_screen.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_color_picker.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/chat/chat_formatter.dart';
import 'package:roomee/features/chat/data/internal_chat_repository.dart';
import 'package:roomee/features/chat/presentation/bloc/internal_chat_cubit.dart';
import 'package:roomee/features/chat/presentation/widgets/conversation_tile.dart';
import 'package:roomee/features/chat/presentation/widgets/internal_chat_avatar.dart';
import 'package:roomee/utils/function_helper.dart';

/// Mục Nội bộ của tab Nhắn tin: nhóm chung và đủ nhân sự theo từng khu trọ.
class InternalChatListScreen extends StatefulWidget {
  final IInternalChatRepository? repository;

  const InternalChatListScreen({super.key, this.repository});

  @override
  State<InternalChatListScreen> createState() => _InternalChatListScreenState();
}

class _InternalChatListScreenState extends State<InternalChatListScreen> {
  /// Ít người thì ẩn ô tìm kiếm cho gọn.
  static const int _minPeopleForSearch = 5;

  late final IInternalChatRepository _repository =
      widget.repository ?? InternalChatRepository();
  late final InternalChatCubit _cubit;
  bool _isVisible = false;
  String _search = '';
  final Set<String> _expandedWorkspaceIds = {};

  @override
  void initState() {
    super.initState();
    _cubit = InternalChatCubit(
      repository: _repository,
      realtimeClient: realtimeClientOf(context),
    );
  }

  /// Tải lại mỗi khi mục này hiện ra: server không gửi realtime về chính máy vừa
  /// thêm nhân sự hoặc đổi vai trò, còn màn này được giữ trong IndexedStack.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isVisible = Visibility.of(context);
    if (isVisible && !_isVisible) _cubit.load();
    _isVisible = isVisible;
  }

  @override
  void dispose() {
    _cubit.close();
    super.dispose();
  }

  String get _query =>
      FunctionHelper.stripDiacritics(_search.trim().toLowerCase());

  /// [user] null là nhóm chung.
  Future<void> _open(
    String workspaceId,
    InternalThreadModel thread, {
    InternalUserModel? user,
  }) async {
    var conversationId = thread.conversationId;
    if (conversationId == null) {
      if (user != null && user.state != InternalUserState.active) {
        AppNotification.showWarning(
          context,
          t('chatInternalReadOnly', {'name': user.displayName}),
        );
        return;
      }
      LoadingScreen.show(context);
      String? error;
      try {
        final conversation = await _repository.openInternal(
          workspaceId,
          userId: user?.userId,
        );
        conversationId = conversation.id;
      } catch (e) {
        error = e is ApiException ? e.message : t('errors.unexpected');
      }
      if (!mounted) return;
      LoadingScreen.hide(context);
      if (error != null) {
        AppNotification.showError(context, error);
        return;
      }
    }
    context.push(
      AppRoutes.internalConversation,
      extra: <String, dynamic>{'conversationId': conversationId},
    );
  }

  Widget? _buildLabel(InternalUserModel user) {
    final stateKey = user.state.labelKey;
    if (stateKey != null) {
      return AppBadge(text: t(stateKey), color: DefaultColors.textSecondary);
    }
    if (user.isOwner) {
      return AppBadge(text: t('chatOwnerBadge'), color: DefaultColors.secondary);
    }
    if (user.isTemporary) {
      return AppBadge(
        text: t('chatInternalTemporary'),
        color: DefaultColors.warning,
      );
    }
    return null;
  }

  Widget _buildTile(
    String workspaceId,
    InternalThreadModel thread, {
    required Widget avatar,
    required String title,
    required String? currentUserId,
    InternalUserModel? user,
  }) {
    final preview = ChatFormatter.internalPreview(
      thread.lastMessage,
      currentUserId,
      isGroup: user == null,
    );
    return ConversationTile(
      avatar: avatar,
      title: title,
      label: user != null ? _buildLabel(user) : null,
      preview: preview.isEmpty ? t('chatWorkspaceNoMessage') : preview,
      time: FunctionHelper.formatTimeOrDate(thread.lastMessage?.createdAt),
      isUnread: thread.unreadCount > 0,
      isDimmed: user != null && user.state != InternalUserState.active,
      onTap: () => _open(workspaceId, thread, user: user),
    );
  }

  int _unreadOf(InternalChatWorkspaceModel item) =>
      item.group.unreadCount +
      item.people.fold(0, (sum, person) => sum + person.thread.unreadCount);

  void _toggleWorkspace(String workspaceId) {
    setState(() {
      if (!_expandedWorkspaceIds.remove(workspaceId)) {
        _expandedWorkspaceIds.add(workspaceId);
      }
    });
  }

  Widget _buildWorkspaceHeader(InternalChatWorkspaceModel item) {
    final workspace = item.workspace;
    final isExpanded = _expandedWorkspaceIds.contains(workspace.id);
    final unread = _unreadOf(item);
    final accentColor = AppColorPicker.parseHex(workspace.color);
    return Material(
      color: isExpanded
          ? accentColor.withValues(alpha: 0.06)
          : DefaultColors.white,
      child: InkWell(
        onTap: () => _toggleWorkspace(workspace.id),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              AppAvatar(
                iconKey: workspace.icon,
                colorHex: workspace.color,
                fallbackIcon: Icons.apartment_rounded,
                size: 40,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      workspace.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: FontSizes.standardUp,
                        fontWeight: unread > 0
                            ? FontWeight.bold
                            : FontWeight.w600,
                        color: DefaultColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t('chatInternalMemberCount', {
                        'count': '${item.people.length}',
                      }),
                      style: const TextStyle(
                        fontSize: FontSizes.small,
                        color: DefaultColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (unread > 0) ...[
                const SizedBox(width: 8),
                Badge(
                  backgroundColor: DefaultColors.danger,
                  label: Text(unread > 99 ? '99+' : '$unread'),
                ),
              ],
              const SizedBox(width: 8),
              AnimatedRotation(
                turns: isExpanded ? 0.5 : 0,
                duration: const Duration(milliseconds: 200),
                child: const Icon(
                  Icons.expand_more_rounded,
                  color: DefaultColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildWorkspace(
    InternalChatWorkspaceModel item, {
    required String? currentUserId,
    required bool isCollapsible,
    required bool showName,
  }) {
    final query = _query;
    final workspace = item.workspace;
    final people = [
      for (final person in item.people)
        if (FunctionHelper.stripDiacritics(
          person.user.displayName.toLowerCase(),
        ).contains(query))
          person,
    ];
    if (query.isNotEmpty && people.isEmpty) return const [];

    final content = <Widget>[
      if (showName)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(
            workspace.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: FontSizes.standard,
              fontWeight: FontWeight.bold,
              color: DefaultColors.textSecondary,
            ),
          ),
        ),
      if (query.isEmpty)
        _buildTile(
          workspace.id,
          item.group,
          avatar: InternalChatAvatar.group(workspace.color),
          title: t('chatInternalGroup'),
          currentUserId: currentUserId,
        ),
      for (final (:user, :thread) in people)
        _buildTile(
          workspace.id,
          thread,
          avatar: InternalChatAvatar(
            name: user.displayName,
            imageUrl: user.avatarUrl,
          ),
          title: [
            user.displayName,
            if (!user.isOwner) ?user.roleName,
          ].join(' · '),
          currentUserId: currentUserId,
          user: user,
        ),
    ];

    if (!isCollapsible) return content;

    final isExpanded = _expandedWorkspaceIds.contains(workspace.id);
    return [
      _buildWorkspaceHeader(item),
      AnimatedSize(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeInOut,
        alignment: Alignment.topCenter,
        child: isExpanded
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: content,
              )
            : const SizedBox(width: double.infinity),
      ),
      const Divider(height: 1, color: DefaultColors.divider),
    ];
  }

  Widget _buildBody(BuildContext context, InternalChatState state) {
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
            onPressed: _cubit.load,
          ),
        ),
      );
    }

    final items = state.items;
    if (items == null) {
      // Chưa hiện ra thì chưa tải, để vòng xoay không chạy ngầm.
      if (!_isVisible) return const SizedBox.shrink();
      return const Center(
        child: CircularProgressIndicator(color: DefaultColors.primary),
      );
    }

    final authState = context.read<AuthBloc>().state;
    final currentUserId = authState is Authenticated
        ? authState.user?.id
        : null;
    final peopleCount = items.fold(0, (sum, item) => sum + item.people.length);
    final isSearching = _query.isNotEmpty;
    final hasMultipleWorkspaces = items.length > 1;
    final rows = [
      for (final item in items)
        ..._buildWorkspace(
          item,
          currentUserId: currentUserId,
          isCollapsible: hasMultipleWorkspaces && !isSearching,
          showName: hasMultipleWorkspaces && isSearching,
        ),
    ];

    return Column(
      children: [
        if (peopleCount >= _minPeopleForSearch || _search.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: AppTextField(
              hintText: t('chatInternalSearchHint'),
              textInputAction: TextInputAction.search,
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: DefaultColors.textSecondary,
              ),
              onChanged: (value) => setState(() => _search = value),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _cubit.load,
            color: DefaultColors.primary,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: rows.isNotEmpty
                  ? rows
                  : [
                      if (items.isEmpty)
                        AppEmptyState(
                          icon: Icons.groups_outlined,
                          title: t('chatInternalEmpty'),
                          subtitle: t('chatInternalEmptyHint'),
                        )
                      else
                        AppEmptyState(
                          icon: Icons.search_off_rounded,
                          title: t('chatInternalSearchEmpty'),
                        ),
                    ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Dịch lại khi đổi ngôn ngữ lúc tab đang được giữ trong IndexedStack.
    Localizations.localeOf(context);
    return BlocBuilder<InternalChatCubit, InternalChatState>(
      bloc: _cubit,
      builder: _buildBody,
    );
  }
}
