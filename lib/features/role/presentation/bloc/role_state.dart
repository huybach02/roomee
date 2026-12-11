part of 'role_bloc.dart';

@immutable
abstract class RoleState {
  const RoleState();
}

class RoleInitial extends RoleState {
  const RoleInitial();
}

class RoleLoading extends RoleState {
  const RoleLoading();
}

class RoleLoaded extends RoleState {
  final String workspaceId;
  final List<RoleModel> roles;
  final int total;
  final int page;
  final int totalPages;
  final bool hasReachedMax;
  final bool isLoadingMore;

  const RoleLoaded({
    required this.workspaceId,
    this.roles = const [],
    this.total = 0,
    this.page = 1,
    this.totalPages = 1,
    this.hasReachedMax = false,
    this.isLoadingMore = false,
  });

  RoleLoaded copyWith({
    List<RoleModel>? roles,
    int? total,
    int? page,
    int? totalPages,
    bool? hasReachedMax,
    bool? isLoadingMore,
  }) {
    return RoleLoaded(
      workspaceId: workspaceId,
      roles: roles ?? this.roles,
      total: total ?? this.total,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      hasReachedMax: hasReachedMax ?? this.hasReachedMax,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }
}

class RoleFailure extends RoleState {
  final String message;

  const RoleFailure(this.message);
}

class RoleCreateSuccess extends RoleState {
  final String workspaceId;
  final RoleModel role;

  const RoleCreateSuccess({required this.workspaceId, required this.role});
}

class RoleUpdateSuccess extends RoleState {
  final String workspaceId;
  final RoleModel role;

  const RoleUpdateSuccess({required this.workspaceId, required this.role});
}

class RoleToggleStatusSuccess extends RoleState {
  final String workspaceId;
  final RoleModel role;

  const RoleToggleStatusSuccess({
    required this.workspaceId,
    required this.role,
  });
}

class RoleDeactivateInUse extends RoleState {
  final String workspaceId;
  final String id;
  final RoleHoldersModel holders;

  const RoleDeactivateInUse({
    required this.workspaceId,
    required this.id,
    required this.holders,
  });
}

class RoleDeleteSuccess extends RoleState {
  final String workspaceId;
  final String id;
  final RoleDeleteResultModel result;

  const RoleDeleteSuccess({
    required this.workspaceId,
    required this.id,
    this.result = const RoleDeleteResultModel(),
  });
}

class RoleDeleteInUse extends RoleState {
  final String workspaceId;
  final String id;
  final RoleHoldersModel holders;

  const RoleDeleteInUse({
    required this.workspaceId,
    required this.id,
    required this.holders,
  });
}
