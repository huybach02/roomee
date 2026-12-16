import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/api_exceptions.dart';
import 'package:roomee/core/realtime/realtime_client.dart';
import 'package:roomee/core/realtime/realtime_event.dart';
import 'package:roomee/core/realtime/realtime_list_sync.dart';
import 'package:roomee/features/listing/data/listing_repository.dart';
import 'package:roomee/utils/constanst.dart';

part 'listing_event.dart';
part 'listing_state.dart';

class ListingBloc extends Bloc<ListingEvent, ListingState> {
  final IListingRepository _listingRepository;
  late final RealtimeListSync<ListingModel> _realtimeSync;
  Map<String, dynamic>? _lastQueryParameters;
  String? _activeWorkspaceId;

  ListingBloc({
    IListingRepository? repository,
    IRealtimeClient? realtimeClient,
    Duration coalescerWindow = const Duration(milliseconds: 500),
  }) : _listingRepository = repository ?? ListingRepository(),
       super(const ListingInitial()) {
    on<ListingLoadEvent>(_onListingLoadRequested);
    on<ListingLoadMoreEvent>(_onListingLoadMoreRequested);
    on<ListingCreateEvent>(_onListingCreateRequested);
    on<ListingRealtimePatchedEvent>(_onListingRealtimePatched);

    _realtimeSync = RealtimeListSync<ListingModel>(
      realtimeClient: realtimeClient,
      entity: RealtimeEntity.listing,
      coalescerWindow: coalescerWindow,
      getId: (listing) => listing.id,
      getUpdatedAt: (listing) => listing.updatedAt,
      getSnapshot: _currentSnapshot,
      getQueryParameters: () => _lastQueryParameters,
      shouldHandle: (event) => event.workspaceId == _activeWorkspaceId,
      fetchPage: (params) => _listingRepository.getListings(
        _activeWorkspaceId!,
        queryParameters: params,
      ),
      fetchById: (id) =>
          _listingRepository.getListingById(_activeWorkspaceId!, id),
      onPatch: (patch) {
        if (!isClosed) {
          add(ListingRealtimePatchedEvent(patch));
        }
      },
    );
  }

  RealtimeListSnapshot<ListingModel>? _currentSnapshot() {
    final currentState = state;
    if (isClosed || currentState is! ListingLoaded) return null;
    return RealtimeListSnapshot<ListingModel>(
      items: currentState.listings,
      total: currentState.total,
      page: currentState.page,
      totalPages: currentState.totalPages,
      hasReachedMax: currentState.hasReachedMax,
    );
  }

  Future<void> _onListingLoadRequested(
    ListingLoadEvent event,
    Emitter<ListingState> emit,
  ) async {
    _realtimeSync.invalidate();
    _activeWorkspaceId = event.workspaceId;
    _lastQueryParameters = event.queryParameters != null
        ? Map<String, dynamic>.from(event.queryParameters!)
        : null;
    emit(const ListingLoading());
    try {
      final params = Map<String, dynamic>.from(event.queryParameters ?? {});
      params['page'] = params['page'] ?? 1;
      params['limit'] = params['limit'] ?? defaultPageSize;

      final pagination = await _listingRepository.getListings(
        event.workspaceId,
        queryParameters: params,
      );
      emit(
        ListingLoaded(
          workspaceId: event.workspaceId,
          listings: pagination.data,
          total: pagination.total,
          page: pagination.page,
          totalPages: pagination.totalPages,
          hasReachedMax: pagination.hasReachedMax,
        ),
      );
    } on ApiException catch (e) {
      emit(ListingFailure(e.message));
    } catch (e) {
      emit(ListingFailure(e.toString()));
    }
  }

  Future<void> _onListingLoadMoreRequested(
    ListingLoadMoreEvent event,
    Emitter<ListingState> emit,
  ) async {
    final currentState = state;
    if (currentState is! ListingLoaded ||
        currentState.workspaceId != event.workspaceId ||
        currentState.hasReachedMax ||
        currentState.isLoadingMore) {
      return;
    }

    _realtimeSync.invalidate();
    emit(currentState.copyWith(isLoadingMore: true));
    try {
      final params = Map<String, dynamic>.from(event.queryParameters ?? {});
      params['page'] = currentState.page + 1;
      params['limit'] = params['limit'] ?? defaultPageSize;

      final pagination = await _listingRepository.getListings(
        event.workspaceId,
        queryParameters: params,
      );

      emit(
        currentState.copyWith(
          listings: [...currentState.listings, ...pagination.data],
          total: pagination.total,
          page: pagination.page,
          totalPages: pagination.totalPages,
          hasReachedMax: pagination.hasReachedMax,
          isLoadingMore: false,
        ),
      );
    } catch (_) {
      emit(currentState.copyWith(isLoadingMore: false));
    }
  }

  Future<void> _onListingCreateRequested(
    ListingCreateEvent event,
    Emitter<ListingState> emit,
  ) async {
    emit(const ListingLoading());
    try {
      final created = await _listingRepository.createListing(
        event.workspaceId,
        event.data,
      );
      emit(
        ListingCreateSuccess(workspaceId: event.workspaceId, listing: created),
      );
    } on ApiException catch (e) {
      emit(ListingFailure(e.message));
    } catch (e) {
      emit(ListingFailure(e.toString()));
    }
  }

  void _onListingRealtimePatched(
    ListingRealtimePatchedEvent event,
    Emitter<ListingState> emit,
  ) {
    final currentState = state;
    final snapshot = _currentSnapshot();
    if (currentState is! ListingLoaded || snapshot == null) return;

    final next = _realtimeSync.applyPatch(event.patch, snapshot);
    if (next == null) return;

    emit(
      ListingLoaded(
        workspaceId: currentState.workspaceId,
        listings: next.items,
        total: next.total,
        page: next.page,
        totalPages: next.totalPages,
        hasReachedMax: next.hasReachedMax,
        isLoadingMore:
            currentState.isLoadingMore &&
            event.patch is! RealtimeReplaceSnapshot<ListingModel>,
      ),
    );
  }

  @override
  Future<void> close() {
    _realtimeSync.dispose();
    return super.close();
  }
}
