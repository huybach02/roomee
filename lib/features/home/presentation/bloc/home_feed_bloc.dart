import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/features/home/data/home_listing_repository.dart';
import 'package:roomee/features/home/data/models/home_listing_model.dart';
import 'package:roomee/utils/constanst.dart';

part 'home_feed_event.dart';
part 'home_feed_state.dart';

class HomeFeedBloc extends Bloc<HomeFeedEvent, HomeFeedState> {
  static const String viewModeStorageKey = 'home_listing_view_mode';

  final IHomeListingRepository _repository;
  final FlutterSecureStorage _storage;
  int _requestId = 0;

  HomeFeedBloc({
    IHomeListingRepository? repository,
    FlutterSecureStorage? storage,
  }) : _repository = repository ?? HomeListingRepository(),
       _storage = storage ?? const FlutterSecureStorage(),
       super(const HomeFeedState()) {
    on<HomeFeedStarted>(_onStarted);
    on<HomeFeedRefreshRequested>(_onRefreshRequested);
    on<HomeFeedLoadMoreRequested>(_onLoadMoreRequested);
    on<HomeFeedFilterChanged>(_onFilterChanged);
    on<HomeFeedSortChanged>(_onSortChanged);
    on<HomeFeedViewModeChanged>(_onViewModeChanged);
    on<HomeFeedClearFiltersRequested>(_onClearFiltersRequested);
  }

  Future<ListingViewMode> _readViewMode() async {
    try {
      final raw = await _storage.read(key: viewModeStorageKey);
      return ListingViewMode.fromValue(raw);
    } catch (_) {
      return ListingViewMode.vertical;
    }
  }

  Future<void> _persistViewMode(ListingViewMode viewMode) async {
    try {
      await _storage.write(key: viewModeStorageKey, value: viewMode.value);
    } catch (_) {
      // Bỏ qua lỗi lưu storage nếu có
    }
  }

  String _errorMessageOf(Object error) =>
      error is ApiException ? error.message : t('listingLoadError');

  Map<String, dynamic> _buildQuery({required int page}) {
    final filters = state.filters;
    final query = <String, dynamic>{
      'page': page,
      'limit': defaultPageSize,
      'sort': state.sort.value,
    };

    if (filters.provinceId != null) query['provinceId'] = filters.provinceId;
    if (filters.wardId != null) query['wardId'] = filters.wardId;
    if (filters.workspaceType != null) {
      query['workspaceType'] = filters.workspaceType!.value;
    }
    if (filters.minPrice != null) query['minPrice'] = filters.minPrice;
    if (filters.maxPrice != null) query['maxPrice'] = filters.maxPrice;
    if (filters.minArea != null) query['minArea'] = filters.minArea;
    if (filters.maxArea != null) query['maxArea'] = filters.maxArea;
    if (filters.genderPreference != null) {
      query['genderPreference'] = filters.genderPreference!.value;
    }
    if (filters.minOccupants != null) {
      query['minOccupants'] = filters.minOccupants;
    }
    if (filters.availableNow) query['availableNow'] = true;
    final search = filters.search?.trim();
    if (search != null && search.isNotEmpty) query['search'] = search;

    return query;
  }

  Future<void> _onStarted(
    HomeFeedStarted event,
    Emitter<HomeFeedState> emit,
  ) async {
    if (state.hasInitialized) return;
    final viewMode = await _readViewMode();
    final filters = HomeFeedFilters(
      provinceId: event.provinceId,
      province: event.province,
    );
    emit(
      state.copyWith(
        viewMode: viewMode,
        filters: filters,
        hasInitialized: true,
        clearError: true,
      ),
    );
    await _loadFirstPage(emit);
  }

  Future<void> _onRefreshRequested(
    HomeFeedRefreshRequested event,
    Emitter<HomeFeedState> emit,
  ) async {
    await _loadFirstPage(emit);
  }

  Future<void> _loadFirstPage(Emitter<HomeFeedState> emit) async {
    final requestId = ++_requestId;
    emit(
      state.copyWith(isLoading: true, isLoadingMore: false, clearError: true),
    );
    try {
      final pagination = await _repository.getFeedListings(
        queryParameters: _buildQuery(page: 1),
      );
      if (isClosed || requestId != _requestId) return;
      emit(
        state.copyWith(
          items: pagination.data,
          total: pagination.total,
          page: pagination.page,
          totalPages: pagination.totalPages,
          isLoading: false,
          isLoadingMore: false,
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed || requestId != _requestId) return;
      emit(
        state.copyWith(
          isLoading: false,
          isLoadingMore: false,
          errorMessage: _errorMessageOf(error),
        ),
      );
    }
  }

  Future<void> _onLoadMoreRequested(
    HomeFeedLoadMoreRequested event,
    Emitter<HomeFeedState> emit,
  ) async {
    if (state.isLoading || state.isLoadingMore || state.hasReachedMax) return;

    final requestId = _requestId;
    emit(state.copyWith(isLoadingMore: true, clearError: true));
    try {
      final pagination = await _repository.getFeedListings(
        queryParameters: _buildQuery(page: state.page + 1),
      );
      if (isClosed || requestId != _requestId) return;

      final existingIds = state.items.map((item) => item.id).toSet();
      final nextItems = pagination.data
          .where((item) => !existingIds.contains(item.id))
          .toList();
      emit(
        state.copyWith(
          items: [...state.items, ...nextItems],
          total: pagination.total,
          page: pagination.page,
          totalPages: pagination.totalPages,
          isLoadingMore: false,
          clearError: true,
        ),
      );
    } catch (error) {
      if (isClosed || requestId != _requestId) return;
      emit(
        state.copyWith(
          isLoadingMore: false,
          errorMessage: _errorMessageOf(error),
        ),
      );
    }
  }

  Future<void> _onFilterChanged(
    HomeFeedFilterChanged event,
    Emitter<HomeFeedState> emit,
  ) async {
    emit(state.copyWith(filters: event.filters, clearError: true));
    await _loadFirstPage(emit);
  }

  Future<void> _onClearFiltersRequested(
    HomeFeedClearFiltersRequested event,
    Emitter<HomeFeedState> emit,
  ) async {
    emit(state.copyWith(filters: const HomeFeedFilters(), clearError: true));
    await _loadFirstPage(emit);
  }

  Future<void> _onSortChanged(
    HomeFeedSortChanged event,
    Emitter<HomeFeedState> emit,
  ) async {
    if (state.sort == event.sort) return;
    emit(state.copyWith(sort: event.sort, clearError: true));
    await _loadFirstPage(emit);
  }

  Future<void> _onViewModeChanged(
    HomeFeedViewModeChanged event,
    Emitter<HomeFeedState> emit,
  ) async {
    if (state.viewMode == event.viewMode) return;
    emit(state.copyWith(viewMode: event.viewMode));
    await _persistViewMode(event.viewMode);
  }
}
