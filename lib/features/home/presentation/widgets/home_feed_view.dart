import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/home/data/home_listing_repository.dart';
import 'package:roomee/features/home/data/models/home_listing_model.dart';
import 'package:roomee/features/home/presentation/bloc/home_feed_bloc.dart';
import 'package:roomee/features/home/presentation/widgets/home_listing_card.dart';

class HomeFeedView extends StatefulWidget {
  final IHomeListingRepository? repository;
  final FlutterSecureStorage? storage;

  const HomeFeedView({super.key, this.repository, this.storage});

  @override
  State<HomeFeedView> createState() => _HomeFeedViewState();
}

class _HomeFeedViewState extends State<HomeFeedView> {
  late final HomeFeedBloc _bloc;

  @override
  void initState() {
    super.initState();
    _bloc = HomeFeedBloc(
      repository: widget.repository,
      storage: widget.storage,
    );
    final user = _currentUser();
    final provinceId = user?.provinceId ?? user?.province?.id;
    _bloc.add(
      HomeFeedStarted(provinceId: provinceId, province: user?.province),
    );
  }

  @override
  void dispose() {
    _bloc.close();
    super.dispose();
  }

  UserModel? _currentUser() {
    try {
      final authState = context.read<AuthBloc>().state;
      return authState is Authenticated ? authState.user : null;
    } on ProviderNotFoundException {
      return null;
    }
  }

  Future<void> _handleRefresh() async {
    final completer = Completer<void>();
    late StreamSubscription<HomeFeedState> subscription;
    subscription = _bloc.stream.listen((state) {
      if (!state.isLoading && state.hasInitialized) {
        subscription.cancel();
        if (!completer.isCompleted) completer.complete();
      }
    });
    _bloc.add(const HomeFeedRefreshRequested());
    await completer.future;
  }

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.metrics.axis == Axis.vertical &&
        notification.metrics.maxScrollExtent > 0 &&
        notification.metrics.pixels >=
            notification.metrics.maxScrollExtent - 200) {
      _bloc.add(const HomeFeedLoadMoreRequested());
    }
    return false;
  }

  Widget _toggleButton({
    required ListingViewMode mode,
    required IconData icon,
    required String tooltip,
  }) {
    return BlocBuilder<HomeFeedBloc, HomeFeedState>(
      buildWhen: (previous, current) => previous.viewMode != current.viewMode,
      builder: (context, state) {
        final selected = state.viewMode == mode;
        return Tooltip(
          message: tooltip,
          child: InkWell(
            key: ValueKey('home-view-mode-${mode.value}'),
            borderRadius: BorderRadius.circular(8),
            onTap: () => _bloc.add(HomeFeedViewModeChanged(mode)),
            child: Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: selected ? DefaultColors.primary : DefaultColors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: selected
                      ? DefaultColors.primary
                      : DefaultColors.border,
                ),
              ),
              child: Icon(
                icon,
                size: 18,
                color: selected
                    ? DefaultColors.white
                    : DefaultColors.textSecondary,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildToolbar(BuildContext context, HomeFeedState state) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: const BoxDecoration(
        color: DefaultColors.white,
        border: Border(bottom: BorderSide(color: DefaultColors.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              t('homeResultsCount', {'count': '${state.total}'}),
              style: const TextStyle(
                fontSize: FontSizes.standard,
                fontWeight: FontWeight.w600,
                color: DefaultColors.textPrimary,
              ),
            ),
          ),
          _toggleButton(
            mode: ListingViewMode.vertical,
            icon: Icons.view_agenda_outlined,
            tooltip: t('homeViewVertical'),
          ),
          const SizedBox(width: 8),
          _toggleButton(
            mode: ListingViewMode.horizontal,
            icon: Icons.view_list_outlined,
            tooltip: t('homeViewHorizontal'),
          ),
        ],
      ),
    );
  }

  Widget _wrapRefresh(Widget child) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return RefreshIndicator(
          color: DefaultColors.primary,
          onRefresh: _handleRefresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [SizedBox(height: constraints.maxHeight, child: child)],
          ),
        );
      },
    );
  }

  Widget _buildContent(BuildContext context, HomeFeedState state) {
    if (state.isLoading && state.items.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: DefaultColors.primary),
      );
    }

    if (state.errorMessage != null && state.items.isEmpty) {
      return _wrapRefresh(
        AppEmptyState(
          icon: Icons.error_outline_rounded,
          iconColor: DefaultColors.danger,
          title: state.errorMessage!,
          action: SizedBox(
            width: 150,
            child: AppButton(
              text: t('retry'),
              type: AppButtonType.outline,
              onPressed: () => _bloc.add(const HomeFeedRefreshRequested()),
            ),
          ),
        ),
      );
    }

    if (state.items.isEmpty) {
      return _wrapRefresh(
        AppEmptyState(
          icon: Icons.search_off_rounded,
          title: t('homeEmptyTitle'),
          subtitle: t('homeEmptySubtitle'),
          action: state.filters.hasActiveFilters
              ? SizedBox(
                  width: 190,
                  child: AppButton(
                    text: t('homeClearFilters'),
                    type: AppButtonType.outline,
                    onPressed: () =>
                        _bloc.add(const HomeFeedClearFiltersRequested()),
                  ),
                )
              : null,
        ),
      );
    }

    return NotificationListener<ScrollNotification>(
      onNotification: _onScrollNotification,
      child: RefreshIndicator(
        color: DefaultColors.primary,
        onRefresh: _handleRefresh,
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          physics: const AlwaysScrollableScrollPhysics(),
          itemCount: state.items.length + (state.isLoadingMore ? 1 : 0),
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            if (index >= state.items.length) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: DefaultColors.primary,
                    ),
                  ),
                ),
              );
            }
            final item = state.items[index];
            return HomeListingCard(
              key: ValueKey('home-listing-${item.id}'),
              item: item,
              viewMode: state.viewMode,
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context);
    return BlocProvider.value(
      value: _bloc,
      child: BlocBuilder<HomeFeedBloc, HomeFeedState>(
        builder: (context, state) {
          return SafeArea(
            bottom: false,
            child: Container(
              color: DefaultColors.background,
              child: Column(
                children: [
                  _buildToolbar(context, state),
                  Expanded(child: _buildContent(context, state)),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
