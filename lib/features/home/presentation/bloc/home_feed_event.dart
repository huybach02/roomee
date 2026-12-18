part of 'home_feed_bloc.dart';

@immutable
abstract class HomeFeedEvent {
  const HomeFeedEvent();
}

class HomeFeedStarted extends HomeFeedEvent {
  final int? provinceId;
  final ProvinceModel? province;

  const HomeFeedStarted({this.provinceId, this.province});
}

class HomeFeedRefreshRequested extends HomeFeedEvent {
  const HomeFeedRefreshRequested();
}

class HomeFeedLoadMoreRequested extends HomeFeedEvent {
  const HomeFeedLoadMoreRequested();
}

class HomeFeedFilterChanged extends HomeFeedEvent {
  final HomeFeedFilters filters;

  const HomeFeedFilterChanged(this.filters);
}

class HomeFeedClearFiltersRequested extends HomeFeedEvent {
  const HomeFeedClearFiltersRequested();
}

class HomeFeedSortChanged extends HomeFeedEvent {
  final HomeListingSort sort;

  const HomeFeedSortChanged(this.sort);
}

class HomeFeedViewModeChanged extends HomeFeedEvent {
  final ListingViewMode viewMode;

  const HomeFeedViewModeChanged(this.viewMode);
}
