part of 'listing_bloc.dart';

@immutable
abstract class ListingState {
  const ListingState();
}

class ListingInitial extends ListingState {
  const ListingInitial();
}

class ListingLoading extends ListingState {
  const ListingLoading();
}

class ListingLoaded extends ListingState {
  final String workspaceId;
  final List<ListingModel> listings;
  final int total;
  final int page;
  final int totalPages;
  final bool hasReachedMax;
  final bool isLoadingMore;

  const ListingLoaded({
    required this.workspaceId,
    this.listings = const [],
    this.total = 0,
    this.page = 1,
    this.totalPages = 1,
    this.hasReachedMax = false,
    this.isLoadingMore = false,
  });

  ListingLoaded copyWith({
    List<ListingModel>? listings,
    int? total,
    int? page,
    int? totalPages,
    bool? hasReachedMax,
    bool? isLoadingMore,
  }) {
    return ListingLoaded(
      workspaceId: workspaceId,
      listings: listings ?? this.listings,
      total: total ?? this.total,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      hasReachedMax: hasReachedMax ?? this.hasReachedMax,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }
}

class ListingFailure extends ListingState {
  final String message;

  const ListingFailure(this.message);
}

class ListingCreateSuccess extends ListingState {
  final String workspaceId;
  final ListingModel listing;

  const ListingCreateSuccess({
    required this.workspaceId,
    required this.listing,
  });
}

class ListingUpdateSuccess extends ListingState {
  final String workspaceId;
  final ListingModel listing;

  const ListingUpdateSuccess({
    required this.workspaceId,
    required this.listing,
  });
}

class ListingPushSuccess extends ListingState {
  final String workspaceId;
  final ListingModel listing;

  const ListingPushSuccess({required this.workspaceId, required this.listing});
}

class ListingDeleteSuccess extends ListingState {
  final String workspaceId;
  final String id;

  const ListingDeleteSuccess({required this.workspaceId, required this.id});
}
