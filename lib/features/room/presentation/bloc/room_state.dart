part of 'room_bloc.dart';

@immutable
abstract class RoomState {
  const RoomState();
}

class RoomInitial extends RoomState {
  const RoomInitial();
}

class RoomLoading extends RoomState {
  const RoomLoading();
}

class RoomLoaded extends RoomState {
  final String workspaceId;
  final List<RoomModel> rooms;
  final int total;
  final int page;
  final int totalPages;
  final bool hasReachedMax;
  final bool isLoadingMore;

  const RoomLoaded({
    required this.workspaceId,
    this.rooms = const [],
    this.total = 0,
    this.page = 1,
    this.totalPages = 1,
    this.hasReachedMax = false,
    this.isLoadingMore = false,
  });

  RoomLoaded copyWith({
    List<RoomModel>? rooms,
    int? total,
    int? page,
    int? totalPages,
    bool? hasReachedMax,
    bool? isLoadingMore,
  }) {
    return RoomLoaded(
      workspaceId: workspaceId,
      rooms: rooms ?? this.rooms,
      total: total ?? this.total,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      hasReachedMax: hasReachedMax ?? this.hasReachedMax,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }
}

class RoomFailure extends RoomState {
  final String message;

  const RoomFailure(this.message);
}

class RoomCreateSuccess extends RoomState {
  final String workspaceId;
  final RoomModel room;

  const RoomCreateSuccess({required this.workspaceId, required this.room});
}

class RoomUpdateSuccess extends RoomState {
  final String workspaceId;
  final RoomModel room;

  const RoomUpdateSuccess({required this.workspaceId, required this.room});
}

class RoomDuplicateSuccess extends RoomState {
  final String workspaceId;
  final RoomModel room;

  const RoomDuplicateSuccess({required this.workspaceId, required this.room});
}

class RoomDeleteSuccess extends RoomState {
  final String workspaceId;
  final String id;

  const RoomDeleteSuccess({required this.workspaceId, required this.id});
}
