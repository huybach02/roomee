import 'package:roomee/core/models/models.dart';
import 'package:roomee/core/network/network.dart';
import 'package:roomee/features/chat/data/models/chat_message_model.dart';
import 'package:roomee/features/chat/data/models/conversation_model.dart';

class ChatRemoteDataSource extends BaseService {
  ChatRemoteDataSource({super.client});

  static const String _endpoint = '/chat';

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
    Map<String, dynamic>? queryParameters,
  }) {
    return getDataAll<List<ChatMessageModel>>(
      '$_endpoint/conversations/$conversationId/messages',
      queryParameters: queryParameters,
      fromJsonT: (json) => (json as List<dynamic>)
          .map((e) => ChatMessageModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Future<ApiResponse<SendMessageResult>> sendMessage(
    String conversationId,
    Map<String, dynamic> data,
  ) {
    return postData<SendMessageResult>(
      '$_endpoint/conversations/$conversationId/messages',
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

  Future<ApiResponse<void>> markRead(String conversationId, int seq) {
    return postData<void>(
      '$_endpoint/conversations/$conversationId/read',
      data: {'seq': '$seq'},
    );
  }
}
