import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/router/app_router.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/core/widgets/app_empty_state.dart';
import 'package:roomee/core/widgets/app_popup_menu.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/core/widgets/filter/app_filter_drawer.dart';
import 'package:roomee/core/widgets/filter/filter_field_config.dart';
import 'package:roomee/features/auth/presentation/bloc/auth_bloc.dart';
import 'package:roomee/features/general/data/general_repository.dart';
import 'package:roomee/features/home/data/home_listing_repository.dart';
import 'package:roomee/features/home/data/models/home_listing_model.dart';
import 'package:roomee/features/home/presentation/bloc/home_feed_bloc.dart';
import 'package:roomee/features/home/presentation/widgets/home_listing_card.dart';
import 'package:roomee/features/home/presentation/widgets/location_picker_sheet.dart';
import 'package:roomee/features/notification/presentation/widgets/notification_badge.dart';
import 'package:roomee/utils/constanst.dart';

/// Feed Trang chủ dùng chung cho HomeScreen, TenantScreen (tab 0) và LandlordScreen (tab 0).
class HomeFeedView extends StatefulWidget {
  final IHomeListingRepository? repository;
  final FlutterSecureStorage? storage;
  final IGeneralRepository? generalRepository;

  const HomeFeedView({
    super.key,
    this.repository,
    this.storage,
    this.generalRepository,
  });

  @override
  State<HomeFeedView> createState() => _HomeFeedViewState();
}

class _HomeFeedViewState extends State<HomeFeedView> {
  late final HomeFeedBloc _bloc;
  final TextEditingController _searchController = TextEditingController();
  Timer? _searchDebounce;
  bool _isFilterOpen = false;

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
    _searchDebounce?.cancel();
    _searchController.dispose();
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

  HomeFeedFilters _withCurrentSearch(HomeFeedFilters filters) {
    final text = _searchController.text.trim();
    return filters.copyWith(search: text.isEmpty ? null : text);
  }

  void _applyFilters(HomeFeedFilters filters) {
    _bloc.add(HomeFeedFilterChanged(filters));
  }

  void _onSearchChanged(String value) {
    setState(() {});
    _searchDebounce?.cancel();
    final trimmed = value.trim();
    _searchDebounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      final current = _bloc.state.filters;
      final nextSearch = trimmed.isEmpty ? null : trimmed;
      if (current.search == nextSearch) return;
      _applyFilters(current.copyWith(search: nextSearch));
    });
  }

  void _clearSearch() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {});
    final current = _bloc.state.filters;
    if (current.search == null) return;
    _applyFilters(current.copyWith(search: null));
  }

  void _clearAllFilters() {
    _searchDebounce?.cancel();
    _searchController.clear();
    setState(() {});
    _bloc.add(const HomeFeedClearFiltersRequested());
  }

  Future<void> _openLocationPicker() async {
    final filters = _bloc.state.filters;
    final result = await LocationPickerSheet.show(
      context,
      selectedProvince: filters.province,
      selectedWard: filters.ward,
      repository: widget.generalRepository,
    );
    if (!mounted || result == null) return;
    final current = _bloc.state.filters;
    _applyFilters(
      _withCurrentSearch(
        current.copyWith(
          provinceId: result.province?.id,
          province: result.province,
          wardId: result.ward?.id,
          ward: result.ward,
        ),
      ),
    );
  }

  void _selectAllQuickFilters() {
    final current = _bloc.state.filters;
    _applyFilters(
      _withCurrentSearch(
        current.copyWith(workspaceType: null, availableNow: false),
      ),
    );
  }

  void _toggleWorkspaceType(WorkspaceType type) {
    final current = _bloc.state.filters;
    final nextType = current.workspaceType == type ? null : type;
    _applyFilters(
      _withCurrentSearch(current.copyWith(workspaceType: nextType)),
    );
  }

  void _toggleAvailableNow() {
    final current = _bloc.state.filters;
    _applyFilters(
      _withCurrentSearch(current.copyWith(availableNow: !current.availableNow)),
    );
  }

  Map<String, dynamic> _drawerFiltersOf(HomeFeedFilters filters) {
    return {
      if (filters.workspaceType != null)
        'workspaceType': filters.workspaceType!.value,
      if (filters.minPrice != null) 'minPrice': filters.minPrice,
      if (filters.maxPrice != null) 'maxPrice': filters.maxPrice,
      if (filters.minArea != null) 'minArea': filters.minArea,
      if (filters.maxArea != null) 'maxArea': filters.maxArea,
      if (filters.genderPreference != null)
        'genderPreference': filters.genderPreference!.value,
      if (filters.minOccupants != null) 'minOccupants': filters.minOccupants,
      if (filters.availableNow) 'availableNow': true,
    };
  }

  WorkspaceType? _parseWorkspaceType(dynamic value) {
    if (value is! String) return null;
    for (final type in WorkspaceType.values) {
      if (type.value == value) return type;
    }
    return null;
  }

  ListingGenderPreference? _parseGenderPreference(dynamic value) {
    if (value is! String) return null;
    for (final pref in ListingGenderPreference.values) {
      if (pref.value == value) return pref;
    }
    return null;
  }

  int? _parseInt(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  double? _parseDouble(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  void _applyDrawerFilters(Map<String, dynamic> values) {
    final current = _bloc.state.filters;
    final next = current.copyWith(
      workspaceType: _parseWorkspaceType(values['workspaceType']),
      minPrice: _parseInt(values['minPrice']),
      maxPrice: _parseInt(values['maxPrice']),
      minArea: _parseDouble(values['minArea']),
      maxArea: _parseDouble(values['maxArea']),
      genderPreference: _parseGenderPreference(values['genderPreference']),
      minOccupants: _parseInt(values['minOccupants']),
      availableNow: values['availableNow'] == true,
    );
    _applyFilters(_withCurrentSearch(next));
  }

  void _resetDrawerFilters() {
    final current = _bloc.state.filters;
    final next = current.copyWith(
      workspaceType: null,
      minPrice: null,
      maxPrice: null,
      minArea: null,
      maxArea: null,
      genderPreference: null,
      minOccupants: null,
      availableNow: false,
    );
    _applyFilters(_withCurrentSearch(next));
  }

  List<FilterFieldConfig> _filterConfigs() {
    return [
      FilterFieldConfig.chips(
        key: 'workspaceType',
        title: t('homeFilterWorkspaceType'),
        options: [
          FilterOption(label: t('filterAll'), value: null),
          FilterOption(
            label: t('homeWorkspaceTypeRentedRoom'),
            value: WorkspaceType.rentedRoom.value,
          ),
          FilterOption(
            label: t('homeWorkspaceTypeApartment'),
            value: WorkspaceType.apartmentMiniHouse.value,
          ),
          FilterOption(
            label: t('homeWorkspaceTypeDormitory'),
            value: WorkspaceType.dormitory.value,
          ),
        ],
      ),
      FilterFieldConfig.range(
        title: t('homeFilterPriceRange'),
        minKey: 'minPrice',
        maxKey: 'maxPrice',
        formatThousands: true,
      ),
      FilterFieldConfig.range(
        title: t('homeFilterAreaRange'),
        minKey: 'minArea',
        maxKey: 'maxArea',
        allowDecimal: true,
      ),
      FilterFieldConfig.chips(
        key: 'genderPreference',
        title: t('homeFilterGender'),
        options: [
          FilterOption(label: t('listingGenderAny'), value: null),
          FilterOption(
            label: t('genderMale'),
            value: ListingGenderPreference.male.value,
          ),
          FilterOption(
            label: t('genderFemale'),
            value: ListingGenderPreference.female.value,
          ),
        ],
      ),
      FilterFieldConfig.chips(
        key: 'minOccupants',
        title: t('homeFilterOccupants'),
        options: [
          FilterOption(label: t('filterAll'), value: null),
          for (final count in const [1, 2, 3, 4])
            FilterOption(
              label: t('homeOccupantsAtLeast', {'count': '$count'}),
              value: count,
            ),
        ],
      ),
      FilterFieldConfig.chips(
        key: 'availableNow',
        title: t('homeFilterAvailability'),
        options: [
          FilterOption(label: t('filterAll'), value: null),
          FilterOption(label: t('homeFilterAvailableNow'), value: true),
        ],
      ),
    ];
  }

  String _workspaceTypeLabel(WorkspaceType type) => switch (type) {
    WorkspaceType.rentedRoom => t('homeWorkspaceTypeRentedRoom'),
    WorkspaceType.apartmentMiniHouse => t('homeWorkspaceTypeApartment'),
    WorkspaceType.dormitory => t('homeWorkspaceTypeDormitory'),
  };

  String _sortLabel(HomeListingSort sort) => switch (sort) {
    HomeListingSort.newest => t('homeSortNewest'),
    HomeListingSort.priceAsc => t('homeSortPriceAsc'),
    HomeListingSort.priceDesc => t('homeSortPriceDesc'),
    HomeListingSort.areaDesc => t('homeSortAreaDesc'),
  };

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

  Widget _buildSortMenu(HomeFeedState state) {
    return AppPopupMenu<HomeListingSort>(
      key: const ValueKey('home-sort-menu'),
      padding: EdgeInsets.zero,
      icon: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _sortLabel(state.sort),
            style: const TextStyle(
              fontSize: FontSizes.small,
              fontWeight: FontWeight.w600,
              color: DefaultColors.textPrimary,
            ),
          ),
          const Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 18,
            color: DefaultColors.textSecondary,
          ),
        ],
      ),
      items: [
        for (final sort in HomeListingSort.values)
          AppMenuItem<HomeListingSort>(
            value: sort,
            title: _sortLabel(sort),
            customWidget: Row(
              children: [
                Expanded(
                  child: Text(
                    _sortLabel(sort),
                    style: TextStyle(
                      fontSize: FontSizes.standard,
                      fontWeight: state.sort == sort
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: state.sort == sort
                          ? DefaultColors.primary
                          : DefaultColors.textPrimary,
                    ),
                  ),
                ),
                if (state.sort == sort)
                  const Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: DefaultColors.primary,
                  ),
              ],
            ),
          ),
      ],
      onSelected: (sort) => _bloc.add(HomeFeedSortChanged(sort)),
    );
  }

  Widget _filterButton(int count) {
    final isActive = count > 0;
    return SizedBox(
      width: 48,
      height: 48,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: IconButton(
              key: const ValueKey('home-filter-button'),
              tooltip: t('filterTitle'),
              onPressed: () {
                setState(() => _isFilterOpen = !_isFilterOpen);
              },
              icon: Icon(
                Icons.tune_rounded,
                color: isActive
                    ? DefaultColors.primary
                    : DefaultColors.textSecondary,
              ),
              style: IconButton.styleFrom(
                backgroundColor: DefaultColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: isActive
                        ? DefaultColors.primary
                        : DefaultColors.border,
                    width: isActive ? 1.5 : 1,
                  ),
                ),
              ),
            ),
          ),
          if (isActive)
            Positioned(
              top: -4,
              right: -4,
              child: Container(
                constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: DefaultColors.primary,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  count.toString(),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: DefaultColors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _quickChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return ChoiceChip(
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: FontSizes.small + 1,
        fontWeight: FontWeight.w600,
        color: selected ? DefaultColors.white : DefaultColors.textPrimary,
      ),
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      selectedColor: DefaultColors.primary,
      backgroundColor: DefaultColors.background,
      side: BorderSide(
        color: selected ? DefaultColors.primary : DefaultColors.border,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
      elevation: 0,
      pressElevation: 0,
    );
  }

  Widget _buildLocationButton(HomeFeedState state) {
    final province = state.filters.province;
    final label = province?.fullName ?? t('homeAllLocations');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 4, 0),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              key: const ValueKey('home-location-button'),
              borderRadius: BorderRadius.circular(8),
              onTap: _openLocationPicker,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 18,
                      color: DefaultColors.primary,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: FontSizes.standardUp,
                          fontWeight: FontWeight.w700,
                          color: DefaultColors.textPrimary,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: DefaultColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
          NotificationBadge(
            child: IconButton(
              tooltip: t('menuNotifications'),
              icon: const Icon(
                Icons.notifications_none_rounded,
                color: DefaultColors.primary,
              ),
              onPressed: () => context.push(AppRoutes.notifications),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchRow(HomeFeedState state) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Row(
        children: [
          Expanded(
            child: AppTextField(
              controller: _searchController,
              hintText: t('homeSearchHint'),
              textInputAction: TextInputAction.search,
              onChanged: _onSearchChanged,
              dense: true,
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
          ),
          const SizedBox(width: 8),
          _filterButton(state.filters.drawerFilterCount),
        ],
      ),
    );
  }

  Widget _buildQuickChips(HomeFeedState state) {
    final filters = state.filters;
    final allSelected = filters.workspaceType == null && !filters.availableNow;
    final chips = <Widget>[
      _quickChip(
        label: t('filterAll'),
        selected: allSelected,
        onTap: _selectAllQuickFilters,
      ),
      for (final type in WorkspaceType.values)
        _quickChip(
          label: _workspaceTypeLabel(type),
          selected: filters.workspaceType == type,
          onTap: () => _toggleWorkspaceType(type),
        ),
      _quickChip(
        label: t('homeFilterAvailableNow'),
        selected: filters.availableNow,
        onTap: _toggleAvailableNow,
      ),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (var i = 0; i < chips.length; i++)
            Padding(
              padding: EdgeInsets.only(right: i == chips.length - 1 ? 0 : 8),
              child: chips[i],
            ),
        ],
      ),
    );
  }

  Widget _buildToolbar(BuildContext context, HomeFeedState state) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: DefaultColors.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              t('homeResultsCount', {'count': '${state.total}'}),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: FontSizes.standard,
                fontWeight: FontWeight.w600,
                color: DefaultColors.textPrimary,
              ),
            ),
          ),
          _buildSortMenu(state),
          const SizedBox(width: 10),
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
                    onPressed: _clearAllFilters,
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
              onTap: () => context.push(
                AppRoutes.listingDetail,
                extra: {'listingId': item.id},
              ),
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
          return PopScope(
            canPop: !_isFilterOpen,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop && _isFilterOpen) {
                setState(() => _isFilterOpen = false);
              }
            },
            child: SafeArea(
              bottom: false,
              child: Stack(
                children: [
                  Container(
                    color: DefaultColors.background,
                    child: Column(
                      children: [
                        Container(
                          color: DefaultColors.white,
                          child: Column(
                            children: [
                              _buildLocationButton(state),
                              _buildSearchRow(state),
                              const SizedBox(height: 10),
                              _buildQuickChips(state),
                              const SizedBox(height: 6),
                              _buildToolbar(context, state),
                            ],
                          ),
                        ),
                        Expanded(child: _buildContent(context, state)),
                      ],
                    ),
                  ),
                  Positioned.fill(
                    child: AppFilterDrawer(
                      isOpen: _isFilterOpen,
                      onClose: () {
                        setState(() => _isFilterOpen = false);
                      },
                      configs: _filterConfigs(),
                      initialFilters: _drawerFiltersOf(state.filters),
                      onApply: _applyDrawerFilters,
                      onReset: _resetDrawerFilters,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
