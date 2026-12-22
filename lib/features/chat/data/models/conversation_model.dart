import 'package:roomee/features/chat/data/models/chat_message_model.dart';

class ChatWorkspaceModel {
  final String id;
  final String name;
  final String? icon;
  final String? color;
  final bool isDeleted;

  const ChatWorkspaceModel({
    required this.id,
    required this.name,
    this.icon,
    this.color,
    this.isDeleted = false,
  });

  factory ChatWorkspaceModel.fromJson(Map<String, dynamic> json) {
    return ChatWorkspaceModel(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String? ?? '',
      icon: json['icon'] as String?,
      color: json['color'] as String?,
      isDeleted: json['isDeleted'] as bool? ?? false,
    );
  }
}

/// Cuộc trò chuyện nhìn từ phía người thuê.
class TenantConversationModel {
  final String id;
  final ChatWorkspaceModel workspace;
  final ChatMessageModel? lastMessage;
  final int unreadCount;

  const TenantConversationModel({
    required this.id,
    required this.workspace,
    this.lastMessage,
    this.unreadCount = 0,
  });

  factory TenantConversationModel.fromJson(Map<String, dynamic> json) {
    final lastMessage = json['lastMessage'] as Map<String, dynamic>?;
    return TenantConversationModel(
      id: json['id']?.toString() ?? '',
      workspace: ChatWorkspaceModel.fromJson(
        json['workspace'] as Map<String, dynamic>? ?? const {},
      ),
      lastMessage: lastMessage != null
          ? ChatMessageModel.fromJson(lastMessage)
          : null,
      unreadCount: json['unreadCount'] as int? ?? 0,
    );
  }
}

/// Thông tin cần để mở màn chat từ một tin đăng.
class ListingChatContextModel {
  final ChatWorkspaceModel workspace;

  /// null nếu người thuê chưa từng nhắn khu trọ này.
  final TenantConversationModel? conversation;
  final ListingCardModel listingCard;
  final bool attachListing;

  const ListingChatContextModel({
    required this.workspace,
    this.conversation,
    required this.listingCard,
    required this.attachListing,
  });

  factory ListingChatContextModel.fromJson(Map<String, dynamic> json) {
    final conversation = json['conversation'] as Map<String, dynamic>?;
    return ListingChatContextModel(
      workspace: ChatWorkspaceModel.fromJson(
        json['workspace'] as Map<String, dynamic>? ?? const {},
      ),
      conversation: conversation != null
          ? TenantConversationModel.fromJson(conversation)
          : null,
      listingCard: ListingCardModel.fromJson(
        json['listingCard'] as Map<String, dynamic>? ?? const {},
      ),
      attachListing: json['attachListing'] as bool? ?? false,
    );
  }
}
