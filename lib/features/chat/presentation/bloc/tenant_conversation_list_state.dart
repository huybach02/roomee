part of 'tenant_conversation_list_bloc.dart';

@immutable
abstract class TenantConversationListState {
  const TenantConversationListState();
}

class TenantConversationListInitial extends TenantConversationListState {
  const TenantConversationListInitial();
}

class TenantConversationListLoading extends TenantConversationListState {
  const TenantConversationListLoading();
}

class TenantConversationListLoaded extends TenantConversationListState {
  final List<TenantConversationModel> conversations;
  final int total;
  final int page;
  final int totalPages;
  final bool hasReachedMax;
  final bool isLoadingMore;

  const TenantConversationListLoaded({
    this.conversations = const [],
    this.total = 0,
    this.page = 1,
    this.totalPages = 1,
    this.hasReachedMax = false,
    this.isLoadingMore = false,
  });

  TenantConversationListLoaded copyWith({
    List<TenantConversationModel>? conversations,
    int? total,
    int? page,
    int? totalPages,
    bool? hasReachedMax,
    bool? isLoadingMore,
  }) {
    return TenantConversationListLoaded(
      conversations: conversations ?? this.conversations,
      total: total ?? this.total,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      hasReachedMax: hasReachedMax ?? this.hasReachedMax,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }
}

class TenantConversationListFailure extends TenantConversationListState {
  final String message;

  const TenantConversationListFailure(this.message);
}
