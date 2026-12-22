part of 'conversation_list_bloc.dart';

@immutable
abstract class ConversationListState {
  const ConversationListState();
}

class ConversationListInitial extends ConversationListState {
  const ConversationListInitial();
}

class ConversationListLoading extends ConversationListState {
  const ConversationListLoading();
}

class ConversationListLoaded<T> extends ConversationListState {
  final List<T> conversations;
  final int total;
  final int page;
  final int totalPages;
  final bool hasReachedMax;
  final bool isLoadingMore;

  const ConversationListLoaded({
    this.conversations = const [],
    this.total = 0,
    this.page = 1,
    this.totalPages = 1,
    this.hasReachedMax = false,
    this.isLoadingMore = false,
  });

  ConversationListLoaded<T> copyWith({
    List<T>? conversations,
    int? total,
    int? page,
    int? totalPages,
    bool? hasReachedMax,
    bool? isLoadingMore,
  }) {
    return ConversationListLoaded<T>(
      conversations: conversations ?? this.conversations,
      total: total ?? this.total,
      page: page ?? this.page,
      totalPages: totalPages ?? this.totalPages,
      hasReachedMax: hasReachedMax ?? this.hasReachedMax,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
    );
  }
}

class ConversationListFailure extends ConversationListState {
  final String message;

  const ConversationListFailure(this.message);
}
