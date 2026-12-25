import 'package:flutter/foundation.dart';
import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/network.dart';

class ChatRemoteDataSource extends BaseService {
  ChatRemoteDataSource({super.client});

  static const String _endpoint = '/chat';

  /// [workspaceId] null là phía người thuê.
  @protected
  String conversationPath(String id, String? workspaceId) => workspaceId == null
      ? '$_endpoint/conversations/$id'
      : '/workspaces/$workspaceId/conversations/$id';

  Future<ApiResponse<PaginationModel<TenantConversationModel>>>
  getConversations({Map<String, dynamic>? queryParameters}) {
    return getDataAll<PaginationModel<TenantConversationModel>>(
      '$_endpoint/conversations',
      queryParameters: queryParameters,
      fromJsonT: (json) => PaginationModel.fromJson(
        json as Map<String, dynamic>,
        (item) =>
            TenantConversationModel.fromJson(item as Map<String, dynamic>),
      ),
    );
  }

  Future<ApiResponse<TenantConversationModel>> getConversationById(String id) {
    return getDataById<TenantConversationModel>(
      '$_endpoint/conversations',
      id,
      fromJsonT: (json) =>
          TenantConversationModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<ListingChatContextModel>> getListingContext(
    String listingId,
  ) {
    return get<ListingChatContextModel>(
      '$_endpoint/listings/$listingId/conversation',
      fromJsonT: (json) =>
          ListingChatContextModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<List<ChatMessageModel>>> getMessages(
    String conversationId, {
    String? workspaceId,
    Map<String, dynamic>? queryParameters,
  }) {
    return getDataAll<List<ChatMessageModel>>(
      '${conversationPath(conversationId, workspaceId)}/messages',
      queryParameters: queryParameters,
      fromJsonT: (json) => (json as List<dynamic>)
          .map((e) => ChatMessageModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<ApiResponse<SendMessageResult>> sendMessage(
    String conversationId,
    Map<String, dynamic> data, {
    String? workspaceId,
  }) {
    return postData<SendMessageResult>(
      '${conversationPath(conversationId, workspaceId)}/messages',
      data: data,
      fromJsonT: (json) =>
          SendMessageResult.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<SendMessageResult>> sendFromListing(
    String listingId,
    Map<String, dynamic> data,
  ) {
    return postData<SendMessageResult>(
      '$_endpoint/listings/$listingId/messages',
      data: data,
      fromJsonT: (json) =>
          SendMessageResult.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<ChatMessageModel>> recallMessage(
    String conversationId,
    String messageId, {
    String? workspaceId,
  }) {
    return postData<ChatMessageModel>(
      '${conversationPath(conversationId, workspaceId)}/messages/$messageId/recall',
      fromJsonT: (json) =>
          ChatMessageModel.fromJson(json as Map<String, dynamic>),
    );
  }

  static List<ChatMessageModel> _parseMessages(dynamic json) =>
      (json as List<dynamic>)
          .map((e) => ChatMessageModel.fromJson(e as Map<String, dynamic>))
          .toList();

  Future<ApiResponse<List<ChatMessageModel>>> getPins(
    String conversationId, {
    String? workspaceId,
  }) {
    return getDataAll<List<ChatMessageModel>>(
      '${conversationPath(conversationId, workspaceId)}/pins',
      fromJsonT: _parseMessages,
    );
  }

  Future<ApiResponse<List<ChatMessageModel>>> setPinned(
    String conversationId,
    String messageId, {
    required bool isPinned,
    String? workspaceId,
  }) {
    final path =
        '${conversationPath(conversationId, workspaceId)}/messages/$messageId/pin';
    return isPinned
        ? putData(path, fromJsonT: _parseMessages)
        : deleteData(path, fromJsonT: _parseMessages);
  }

  Future<ApiResponse<ChatMessageModel>> react(
    String conversationId,
    String messageId,
    String? emoji, {
    String? workspaceId,
  }) {
    return putData<ChatMessageModel>(
      '${conversationPath(conversationId, workspaceId)}/messages/$messageId/reaction',
      data: {'emoji': emoji},
      fromJsonT: (json) =>
          ChatMessageModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<void>> hideMessage(
    String conversationId,
    String messageId, {
    String? workspaceId,
  }) {
    return deleteData<void>(
      '${conversationPath(conversationId, workspaceId)}/messages',
      id: messageId,
    );
  }

  Future<ApiResponse<List<ChatReadModel>>> getReads(
    String conversationId, {
    String? workspaceId,
  }) {
    return getDataAll<List<ChatReadModel>>(
      '${conversationPath(conversationId, workspaceId)}/reads',
      fromJsonT: (json) => (json as List<dynamic>)
          .map((e) => ChatReadModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<ApiResponse<void>> sendTyping(
    String conversationId, {
    String? workspaceId,
  }) {
    return postData<void>(
      '${conversationPath(conversationId, workspaceId)}/typing',
    );
  }

  Future<ApiResponse<void>> markRead(
    String conversationId,
    int seq, {
    String? workspaceId,
  }) {
    return postData<void>(
      '${conversationPath(conversationId, workspaceId)}/read',
      data: {'seq': '$seq'},
    );
  }

  Future<ApiResponse<void>> setConversationPinned(
    String conversationId, {
    required bool isPinned,
    String? workspaceId,
  }) {
    final path = '${conversationPath(conversationId, workspaceId)}/pin';
    return isPinned ? putData<void>(path) : deleteData<void>(path);
  }

  Future<ApiResponse<ChatBadgeCount>> getBadge() {
    return getDataSelect<ChatBadgeCount>(
      '$_endpoint/badge',
      fromJsonT: (json) => (
        total: (json as Map<String, dynamic>)['count'] as int? ?? 0,
        internal: json['internalCount'] as int? ?? 0,
      ),
    );
  }

  Future<ApiResponse<List<ChatWorkspaceSummaryModel>>> getWorkspaceSummaries() {
    return getDataAll<List<ChatWorkspaceSummaryModel>>(
      '$_endpoint/workspaces',
      fromJsonT: (json) => (json as List<dynamic>)
          .map(
            (e) =>
                ChatWorkspaceSummaryModel.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
    );
  }

  Future<ApiResponse<PaginationModel<WorkspaceConversationModel>>>
  getWorkspaceConversations(
    String workspaceId, {
    Map<String, dynamic>? queryParameters,
  }) {
    return getDataAll<PaginationModel<WorkspaceConversationModel>>(
      '/workspaces/$workspaceId/conversations',
      queryParameters: queryParameters,
      fromJsonT: (json) => PaginationModel.fromJson(
        json as Map<String, dynamic>,
        (item) =>
            WorkspaceConversationModel.fromJson(item as Map<String, dynamic>),
      ),
    );
  }

  Future<ApiResponse<WorkspaceConversationDetailModel>>
  getWorkspaceConversationDetail(String workspaceId, String id) {
    return get<WorkspaceConversationDetailModel>(
      conversationPath(id, workspaceId),
      fromJsonT: (json) => WorkspaceConversationDetailModel.fromJson(
        json as Map<String, dynamic>,
      ),
    );
  }

  Future<ApiResponse<List<ChatMentionModel>>> getMentionables(
    String? workspaceId,
    String id,
  ) {
    return getDataAll<List<ChatMentionModel>>(
      '${conversationPath(id, workspaceId)}/mentionables',
      fromJsonT: (json) => (json as List<dynamic>)
          .map((e) => ChatMentionModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<ApiResponse<void>> join(String workspaceId, String id) {
    return postData<void>('${conversationPath(id, workspaceId)}/join');
  }

  Future<ApiResponse<void>> leave(String workspaceId, String id) {
    return postData<void>('${conversationPath(id, workspaceId)}/leave');
  }

  Future<ApiResponse<void>> removeMember(
    String workspaceId,
    String id,
    String userId,
  ) {
    return deleteData<void>(
      '${conversationPath(id, workspaceId)}/members',
      id: userId,
    );
  }
}
