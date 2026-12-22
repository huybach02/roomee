import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/features/chat/presentation/bloc/conversation_list_bloc.dart';

/// Phần thân của danh sách cuộc trò chuyện: tải thêm, kéo để làm mới, trống, lỗi.
class ConversationListView<T> extends StatefulWidget {
  final Widget Function(T conversation) itemBuilder;
  final Widget empty;

  const ConversationListView({
    super.key,
    required this.itemBuilder,
    required this.empty,
  });

  @override
  State<ConversationListView<T>> createState() =>
      _ConversationListViewState<T>();
}

class _ConversationListViewState<T> extends State<ConversationListView<T>> {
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
    context.read<ConversationListBloc<T>>().add(
      const ConversationListLoadEvent(),
    );
  }

  void _onScroll() {
    if (_scrollController.position.extentAfter <= 200) {
      context.read<ConversationListBloc<T>>().add(
        const ConversationListLoadMoreEvent(),
      );
    }
  }

  Widget _buildList(ConversationListLoaded<T> state) {
    final conversations = state.conversations;
    return RefreshIndicator(
      onRefresh: () async => _load(),
      color: DefaultColors.primary,
      child: conversations.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [widget.empty],
            )
          : ListView.separated(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: conversations.length + (state.isLoadingMore ? 1 : 0),
              separatorBuilder: (_, _) =>
                  const Divider(height: 1, color: DefaultColors.divider),
              itemBuilder: (context, index) => index < conversations.length
                  ? widget.itemBuilder(conversations[index])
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
    return BlocBuilder<ConversationListBloc<T>, ConversationListState>(
      builder: (context, state) {
        if (state is ConversationListLoaded<T>) return _buildList(state);
        if (state is ConversationListFailure) {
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
