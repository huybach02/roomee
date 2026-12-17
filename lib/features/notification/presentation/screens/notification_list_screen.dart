import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/features/notification/notification_navigator.dart';
import 'package:roomee/features/notification/presentation/bloc/notification_bloc.dart';
import 'package:roomee/features/notification/presentation/widgets/notification_badge.dart';
import 'package:roomee/features/notification/presentation/widgets/notification_tile.dart';

class NotificationListScreen extends StatefulWidget {
  const NotificationListScreen({super.key});

  @override
  State<NotificationListScreen> createState() => _NotificationListScreenState();
}

class _NotificationListScreenState extends State<NotificationListScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _load() {
    context.read<NotificationBloc>().add(const NotificationLoadEvent());
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.maxScrollExtent - position.pixels <= 200) {
      context.read<NotificationBloc>().add(const NotificationLoadMoreEvent());
    }
  }

  void _onTap(NotificationModel notification) {
    if (!notification.isRead) {
      context.read<NotificationBloc>().add(
        NotificationMarkReadEvent(notification.id),
      );
    }
    NotificationNavigator.open(context, notification);
  }

  bool _canMarkAllRead(NotificationLoaded? loaded) {
    if (loaded == null) return false;
    final unreadCount = notificationBadgeCubitOf(context)?.state ?? 0;
    return loaded.hasUnread || unreadCount > 0;
  }

  Widget _buildList(NotificationLoaded loaded) {
    return RefreshIndicator(
      onRefresh: () async => _load(),
      color: DefaultColors.primary,
      child: ListView.separated(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount:
            loaded.notifications.length + (loaded.isLoadingMore ? 1 : 0),
        separatorBuilder: (_, _) =>
            const Divider(height: 1, color: DefaultColors.divider),
        itemBuilder: (context, index) {
          if (index >= loaded.notifications.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: DefaultColors.primary,
                  ),
                ),
              ),
            );
          }
          final notification = loaded.notifications[index];
          return NotificationTile(
            notification: notification,
            onTap: () => _onTap(notification),
          );
        },
      ),
    );
  }

  Widget _buildBody(NotificationState state) {
    if (state is NotificationFailure) {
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
    if (state is! NotificationLoaded) {
      return const Center(
        child: CircularProgressIndicator(color: DefaultColors.primary),
      );
    }
    if (state.notifications.isEmpty) {
      return RefreshIndicator(
        onRefresh: () async => _load(),
        color: DefaultColors.primary,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            AppEmptyState(
              icon: Icons.notifications_none_rounded,
              title: t('notificationEmpty'),
            ),
          ],
        ),
      );
    }
    return _buildList(state);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<NotificationBloc, NotificationState>(
      builder: (context, state) {
        final loaded = state is NotificationLoaded ? state : null;

        return Scaffold(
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
              onPressed: () => context.pop(),
            ),
            title: Text(
              t('notificationTitle'),
              style: const TextStyle(
                color: DefaultColors.primary,
                fontSize: FontSizes.medium,
                fontWeight: FontWeight.bold,
              ),
            ),
            actions: [
              if (_canMarkAllRead(loaded))
                TextButton(
                  onPressed: () => context.read<NotificationBloc>().add(
                    const NotificationMarkAllReadEvent(),
                  ),
                  child: Text(
                    t('notificationMarkAllRead'),
                    style: const TextStyle(
                      color: DefaultColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          body: _buildBody(state),
        );
      },
    );
  }
}
