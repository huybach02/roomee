import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/permission/permission_extension.dart';
import 'package:roomee/core/permission/permission_gate.dart';
import 'package:roomee/core/permission/permission_keys.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_confirm_dialog.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/listing/presentation/bloc/listing_bloc.dart';
import 'package:roomee/features/listing/presentation/widgets/listing_card.dart';
import 'package:roomee/utils/constanst.dart';

class ListListingScreen extends StatefulWidget {
  final String workspaceId;

  const ListListingScreen({super.key, required this.workspaceId});

  @override
  State<ListListingScreen> createState() => _ListListingScreenState();
}

class _ListListingScreenState extends State<ListListingScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _searchDebounce;
  String _search = '';
  ListingStatus? _status;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadListings();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.maxScrollExtent - position.pixels <= 200) {
      context.read<ListingBloc>().add(
        ListingLoadMoreEvent(
          workspaceId: widget.workspaceId,
          queryParameters: _buildQueryParams(),
        ),
      );
    }
  }

  Map<String, dynamic> _buildQueryParams() {
    return {
      if (_search.isNotEmpty) 'search': _search,
      if (_status != null) 'status': _status!.value,
    };
  }

  void _loadListings() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    context.read<ListingBloc>().add(
      ListingLoadEvent(
        workspaceId: widget.workspaceId,
        queryParameters: _buildQueryParams(),
      ),
    );
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      _search = value.trim();
      _loadListings();
    });
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    _search = '';
    setState(() {});
    _loadListings();
  }

  void _onStatusFilterChanged(ListingStatus? status) {
    if (status == _status) return;
    setState(() => _status = status);
    _loadListings();
  }

  Future<void> _openEdit(String listingId) async {
    final result = await context.push<bool>(
      AppRoutes.editListing,
      extra: {'workspaceId': widget.workspaceId, 'listingId': listingId},
    );
    if (result == true && mounted) {
      _loadListings();
    }
  }

  void _toggleStatus(ListingModel listing) {
    context.read<ListingBloc>().add(
      ListingStatusEvent(
        workspaceId: widget.workspaceId,
        id: listing.id,
        status: listing.status == ListingStatus.published
            ? ListingStatus.hidden
            : ListingStatus.published,
      ),
    );
  }

  void _pushListing(String listingId) {
    context.read<ListingBloc>().add(
      ListingPushEvent(workspaceId: widget.workspaceId, id: listingId),
    );
  }

  void _confirmDelete(ListingModel listing) {
    AppConfirmDialog.show(
      context,
      title: t('deleteConfirmTitle'),
      message: t('listingDeleteConfirm', {'code': listing.room.code}),
      confirmText: t('actionDelete'),
      isDanger: true,
      onConfirm: () {
        context.read<ListingBloc>().add(
          ListingDeleteEvent(workspaceId: widget.workspaceId, id: listing.id),
        );
      },
    );
  }

  Future<void> _openCreate() async {
    final result = await context.push<bool>(
      AppRoutes.createListing,
      extra: {'workspaceId': widget.workspaceId},
    );
    if (result == true && mounted) {
      _loadListings();
    }
  }

  void _openPreview(String listingId) {
    context.push(
      AppRoutes.previewListing,
      extra: {'workspaceId': widget.workspaceId, 'listingId': listingId},
    );
  }

  Widget _buildHeader(ListingLoaded? loaded) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('listingListTitle'),
                      style: const TextStyle(
                        fontSize: FontSizes.medium,
                        fontWeight: FontWeight.bold,
                        color: DefaultColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      t('listingTotal', {
                        'count': (loaded?.total ?? 0).toString(),
                      }),
                      style: const TextStyle(
                        fontSize: FontSizes.small,
                        color: DefaultColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              PermissionGate(
                permission: Perm.listingCreate,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: SizedBox(
                    width: 148,
                    child: AppButton(
                      text: t('listingAdd'),
                      height: 42,
                      fontSize: FontSizes.small + 1,
                      onPressed: _openCreate,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _searchController,
            hintText: t('listingSearchHint'),
            textInputAction: TextInputAction.search,
            onChanged: _onSearchChanged,
            prefixIcon: const Icon(
              Icons.search,
              color: DefaultColors.textSecondary,
            ),
            suffixIcon: _searchController.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: DefaultColors.textSecondary,
                      size: 20,
                    ),
                    onPressed: _clearSearch,
                  ),
          ),
          const SizedBox(height: 10),
          _buildStatusFilter(),
        ],
      ),
    );
  }

  Widget _buildStatusFilter() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        spacing: 8,
        children: [
          for (final status in const [
            null,
            ListingStatus.published,
            ListingStatus.draft,
            ListingStatus.hidden,
          ])
            ChoiceChip(
              label: Text(
                t(status?.labelKey ?? 'filterAll'),
                style: TextStyle(
                  fontSize: FontSizes.small,
                  fontWeight: FontWeight.w600,
                  color: status == _status
                      ? DefaultColors.white
                      : DefaultColors.textPrimary,
                ),
              ),
              selected: status == _status,
              showCheckmark: false,
              selectedColor: DefaultColors.primary,
              backgroundColor: DefaultColors.background,
              side: BorderSide(
                color: status == _status
                    ? DefaultColors.primary
                    : DefaultColors.border,
              ),
              onSelected: (_) => _onStatusFilterChanged(status),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    if (_search.isNotEmpty || _status != null) {
      return AppEmptyState(
        icon: Icons.search_off_rounded,
        title: t('listingSearchEmptyTitle'),
      );
    }
    return AppEmptyState(
      icon: Icons.campaign_outlined,
      title: t('listingEmptyTitle'),
      subtitle: t('listingEmptySubtitle'),
      action: PermissionGate(
        permission: Perm.listingCreate,
        child: SizedBox(
          width: 190,
          child: AppButton(text: t('listingAdd'), onPressed: _openCreate),
        ),
      ),
    );
  }

  Widget _buildErrorState(String message) {
    return AppEmptyState(
      icon: Icons.error_outline_rounded,
      iconColor: DefaultColors.danger,
      title: message,
      action: SizedBox(
        width: 140,
        child: AppButton(
          text: t('retry'),
          type: AppButtonType.outline,
          onPressed: _loadListings,
        ),
      ),
    );
  }

  Widget _buildList(ListingLoaded loaded) {
    return RefreshIndicator(
      onRefresh: () async => _loadListings(),
      color: DefaultColors.primary,
      child: ListView.separated(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        itemCount: loaded.listings.length + (loaded.isLoadingMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index >= loaded.listings.length) {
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
          final listing = loaded.listings[index];
          return ListingCard(
            listing: listing,
            onTap: () => _openPreview(listing.id),
            onEdit: context.can(Perm.listingEdit)
                ? () => _openEdit(listing.id)
                : null,
            onToggleStatus: context.can(Perm.listingEdit)
                ? () => _toggleStatus(listing)
                : null,
            onPush: context.can(Perm.listingEdit)
                ? () => _pushListing(listing.id)
                : null,
            onDelete: context.can(Perm.listingDelete)
                ? () => _confirmDelete(listing)
                : null,
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ListingBloc, ListingState>(
      listener: (context, state) {
        if (state is ListingFailure) {
          AppNotification.showError(context, state.message);
        } else if (state is ListingUpdateSuccess) {
          AppNotification.showSuccess(
            context,
            t(
              state.listing.status == ListingStatus.hidden
                  ? 'listingHidden'
                  : 'listingPublished',
            ),
          );
          _loadListings();
        } else if (state is ListingPushSuccess) {
          AppNotification.showSuccess(context, t('listingPushed'));
          _loadListings();
        } else if (state is ListingDeleteSuccess) {
          AppNotification.showSuccess(context, t('listingDeleted'));
          _loadListings();
        }
      },
      builder: (context, state) {
        final loaded = state is ListingLoaded ? state : null;

        final Widget body;
        if (state is ListingFailure) {
          body = _buildErrorState(state.message);
        } else if (loaded == null) {
          body = const Center(
            child: CircularProgressIndicator(color: DefaultColors.primary),
          );
        } else if (loaded.listings.isEmpty) {
          body = _buildEmptyState();
        } else {
          body = _buildList(loaded);
        }

        return Column(
          children: [
            _buildHeader(loaded),
            Expanded(child: body),
          ],
        );
      },
    );
  }
}
