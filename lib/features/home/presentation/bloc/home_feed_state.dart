part of 'home_feed_bloc.dart';

const Object _unsetFilter = Object();

@immutable
class HomeFeedFilters {
  final int? provinceId;
  final ProvinceModel? province;
  final int? wardId;
  final WardModel? ward;
  final WorkspaceType? workspaceType;
  final int? minPrice;
  final int? maxPrice;
  final double? minArea;
  final double? maxArea;
  final ListingGenderPreference? genderPreference;
  final int? minOccupants;
  final bool availableNow;
  final String? search;

  const HomeFeedFilters({
    this.provinceId,
    this.province,
    this.wardId,
    this.ward,
    this.workspaceType,
    this.minPrice,
    this.maxPrice,
    this.minArea,
    this.maxArea,
    this.genderPreference,
    this.minOccupants,
    this.availableNow = false,
    this.search,
  });

  bool get hasActiveFilters =>
      provinceId != null ||
      wardId != null ||
      workspaceType != null ||
      minPrice != null ||
      maxPrice != null ||
      minArea != null ||
      maxArea != null ||
      genderPreference != null ||
      minOccupants != null ||
      availableNow ||
      (search?.trim().isNotEmpty ?? false);

  int get activeFilterCount {
    var count = drawerFilterCount;
    if (provinceId != null || wardId != null) count++;
    if (search?.trim().isNotEmpty ?? false) count++;
    return count;
  }

  /// Số bộ lọc trong AppFilterDrawer (dùng cho badge ở nút tune).
  int get drawerFilterCount {
    var count = 0;
    if (workspaceType != null) count++;
    if (minPrice != null || maxPrice != null) count++;
    if (minArea != null || maxArea != null) count++;
    if (genderPreference != null) count++;
    if (minOccupants != null) count++;
    if (availableNow) count++;
    return count;
  }

  HomeFeedFilters copyWith({
    Object? provinceId = _unsetFilter,
    Object? province = _unsetFilter,
    Object? wardId = _unsetFilter,
    Object? ward = _unsetFilter,
    Object? workspaceType = _unsetFilter,
    Object? minPrice = _unsetFilter,
    Object? maxPrice = _unsetFilter,
    Object? minArea = _unsetFilter,
    Object? maxArea = _unsetFilter,
    Object? genderPreference = _unsetFilter,
    Object? minOccupants = _unsetFilter,
    bool? availableNow,
    Object? search = _unsetFilter,
  }) {
    return HomeFeedFilters(
      provinceId: identical(provinceId, _unsetFilter)
          ? this.provinceId
          : provinceId as int?,
      province: identical(province, _unsetFilter)
          ? this.province
          : province as ProvinceModel?,
      wardId: identical(wardId, _unsetFilter) ? this.wardId : wardId as int?,
      ward: identical(ward, _unsetFilter) ? this.ward : ward as WardModel?,
      workspaceType: identical(workspaceType, _unsetFilter)
          ? this.workspaceType
          : workspaceType as WorkspaceType?,
      minPrice: identical(minPrice, _unsetFilter)
          ? this.minPrice
          : minPrice as int?,
      maxPrice: identical(maxPrice, _unsetFilter)
          ? this.maxPrice
          : maxPrice as int?,
      minArea: identical(minArea, _unsetFilter)
          ? this.minArea
          : minArea as double?,
      maxArea: identical(maxArea, _unsetFilter)
          ? this.maxArea
          : maxArea as double?,
      genderPreference: identical(genderPreference, _unsetFilter)
          ? this.genderPreference
          : genderPreference as ListingGenderPreference?,
      minOccupants: identical(minOccupants, _unsetFilter)
          ? this.minOccupants
          : minOccupants as int?,
      availableNow: availableNow ?? this.availableNow,
      search: identical(search, _unsetFilter) ? this.search : search as String?,
    );
  }
}

@immutable
class HomeFeedState {
  final List<HomeListingModel> items;
  final int total;
  final int page;
  final int totalPages;
  final bool isLoading;
  final bool isLoadingMore;
  final String? errorMessage;
  final HomeFeedFilters filters;
  final HomeListingSort sort;
  final ListingViewMode viewMode;
  final bool hasInitialized;

  const HomeFeedState({
    this.items = const [],
    this.total = 0,
    this.page = 1,
    this.totalPages = 1,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.errorMessage,
    this.filters = const HomeFeedFilters(),
    this.sort = HomeListingSort.newest,
    this.viewMode = ListingViewMode.vertical,
    this.hasInitialized = false,
  });

  bool get hasReachedMax => page >= totalPages;

  HomeFeedState copyWith({
    List<HomeListingModel>? items,
    int? total,
    int? page,
    int? totalPages,
    bool? isLoading,
    bool? isLoadingMore,
    String? errorMessage,
    bool clearError = false,
    HomeFeedFilters? filters,
    HomeListingSort? sort,
    ListingViewMode? viewMode,
    bool? hasInitialized,
  }) {
    return HomeFeedState(
      items: items ?? this.items,
      total: total ?? this.total,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      filters: filters ?? this.filters,
      sort: sort ?? this.sort,
      viewMode: viewMode ?? this.viewMode,
      hasInitialized: hasInitialized ?? this.hasInitialized,
    );
  }
}
