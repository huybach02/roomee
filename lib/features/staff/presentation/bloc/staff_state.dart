part of 'staff_bloc.dart';

@immutable
abstract class StaffState {
  const StaffState();
}

class StaffInitial extends StaffState {
  const StaffInitial();
}

class StaffLoading extends StaffState {
  const StaffLoading();
}

class StaffLoaded extends StaffState {
  final String workspaceId;
  final List<StaffModel> staffs;
  final int total;
  final int page;
  final int totalPages;
  final bool hasReachedMax;
  final bool isLoadingMore;

  const StaffLoaded({
    required this.workspaceId,
    this.staffs = const [],
    this.total = 0,
    this.page = 1,
    this.totalPages = 1,
    this.hasReachedMax = false,
    this.isLoadingMore = false,
  });

  StaffLoaded copyWith({
    List<StaffModel>? staffs,
    int? total,
    int? page,
    int? totalPages,
    bool? hasReachedMax,
    bool? isLoadingMore,
  }) {
    return StaffLoaded(
      workspaceId: workspaceId,
      staffs: staffs ?? this.staffs,
      total: total ?? this.total,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      hasReachedMax: hasReachedMax ?? this.hasReachedMax,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }
}

class StaffFailure extends StaffState {
  final String message;

  const StaffFailure(this.message);
}

class StaffCreateSuccess extends StaffState {
  final String workspaceId;
  final StaffModel staff;

  const StaffCreateSuccess({required this.workspaceId, required this.staff});
}

class StaffUpdateSuccess extends StaffState {
  final String workspaceId;
  final StaffModel staff;

  const StaffUpdateSuccess({required this.workspaceId, required this.staff});
}

class StaffDeleteSuccess extends StaffState {
  final String workspaceId;
  final String id;

  const StaffDeleteSuccess({required this.workspaceId, required this.id});
}
