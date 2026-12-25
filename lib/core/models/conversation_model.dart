import 'package:roomee/core/models/chat_message_model.dart';

/// Số cuộc trò chuyện cần chú ý: [total] đã gồm [internal] là phần chat nội bộ.
typedef ChatBadgeCount = ({int total, int internal});

class ChatWorkspaceModel {
  final String id;
  final String name;
  final String code;
  final String? icon;
  final String? color;
  final bool isDeleted;

  const ChatWorkspaceModel({
    required this.id,
    required this.name,
    this.code = '',
    this.icon,
    this.color,
    this.isDeleted = false,
  });

  factory ChatWorkspaceModel.fromJson(Map<String, dynamic> json) {
    return ChatWorkspaceModel(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String? ?? '',
      code: json['code'] as String? ?? '',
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

  /// Người đang xem đã ghim.
  final bool isPinned;

  const TenantConversationModel({
    required this.id,
    required this.workspace,
    this.lastMessage,
    this.unreadCount = 0,
    this.isPinned = false,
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
      isPinned: json['isPinned'] as bool? ?? false,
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

enum ConversationFilter {
  all('chatFilterAll'),
  awaiting('chatFilterAwaiting'),
  mentioned('chatFilterMentioned'),
  unread('chatFilterUnread');

  final String labelKey;
  const ConversationFilter(this.labelKey);
}

class ChatTenantModel {
  final String id;
  final String? name;
  final String? avatarUrl;

  const ChatTenantModel({required this.id, this.name, this.avatarUrl});

  factory ChatTenantModel.fromJson(Map<String, dynamic> json) {
    return ChatTenantModel(
      id: json['id']?.toString() ?? '',
      name: json['name'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
    );
  }
}

/// Cuộc trò chuyện nhìn từ phía khu trọ.
class WorkspaceConversationModel {
  final String id;
  final String workspaceId;
  final ChatTenantModel tenant;
  final ChatMessageModel? lastMessage;
  final bool awaitingReply;
  final int unreadCount;
  final bool mentionedMe;

  /// Người đang xem đã ghim.
  final bool isPinned;

  const WorkspaceConversationModel({
    required this.id,
    required this.workspaceId,
    required this.tenant,
    this.lastMessage,
    this.awaitingReply = false,
    this.unreadCount = 0,
    this.mentionedMe = false,
    this.isPinned = false,
  });

  factory WorkspaceConversationModel.fromJson(Map<String, dynamic> json) {
    final lastMessage = json['lastMessage'] as Map<String, dynamic>?;
    return WorkspaceConversationModel(
      id: json['id']?.toString() ?? '',
      workspaceId: json['workspaceId']?.toString() ?? '',
      tenant: ChatTenantModel.fromJson(
        json['tenant'] as Map<String, dynamic>? ?? const {},
      ),
      lastMessage: lastMessage != null
          ? ChatMessageModel.fromJson(lastMessage)
          : null,
      awaitingReply: json['awaitingReply'] as bool? ?? false,
      unreadCount: json['unreadCount'] as int? ?? 0,
      mentionedMe: json['mentionedMe'] as bool? ?? false,
      isPinned: json['isPinned'] as bool? ?? false,
    );
  }
}

class ConversationMemberModel {
  final String userId;
  final String? name;
  final bool isOwner;

  /// Được chủ trọ giao, không tự rời được.
  final bool isAssigned;

  const ConversationMemberModel({
    required this.userId,
    this.name,
    this.isOwner = false,
    this.isAssigned = false,
  });

  factory ConversationMemberModel.fromJson(Map<String, dynamic> json) {
    return ConversationMemberModel(
      userId: json['userId']?.toString() ?? '',
      name: json['name'] as String?,
      isOwner: json['isOwner'] as bool? ?? false,
      isAssigned: json['joinedVia'] == 'assigned',
    );
  }
}

class WorkspaceConversationDetailModel {
  final ChatWorkspaceModel workspace;
  final ChatTenantModel tenant;

  /// Người đang xem là thành viên và còn quyền trả lời.
  final bool isMember;
  final bool canLeave;
  final List<ConversationMemberModel> members;

  const WorkspaceConversationDetailModel({
    required this.workspace,
    required this.tenant,
    this.isMember = false,
    this.canLeave = false,
    this.members = const [],
  });

  factory WorkspaceConversationDetailModel.fromJson(Map<String, dynamic> json) {
    return WorkspaceConversationDetailModel(
      workspace: ChatWorkspaceModel.fromJson(
        json['workspace'] as Map<String, dynamic>? ?? const {},
      ),
      tenant: ChatTenantModel.fromJson(
        json['tenant'] as Map<String, dynamic>? ?? const {},
      ),
      isMember: json['isMember'] as bool? ?? false,
      canLeave: json['canLeave'] as bool? ?? false,
      members: (json['members'] as List<dynamic>? ?? [])
          .map(
            (e) => ConversationMemberModel.fromJson(e as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}

/// Một khu trọ trong tab Nhắn tin kèm các bộ đếm của người đang xem.
class ChatWorkspaceSummaryModel {
  final ChatWorkspaceModel workspace;
  final int total;
  final int awaiting;
  final int mentioned;
  final int unread;

  /// Số cuộc trò chuyện chưa đọc mà người dùng cần xử lý, cộng lại khớp badge tab Nhắn tin.
  final int attention;
  final ChatMessageModel? lastMessage;

  const ChatWorkspaceSummaryModel({
    required this.workspace,
    this.total = 0,
    this.awaiting = 0,
    this.mentioned = 0,
    this.unread = 0,
    this.attention = 0,
    this.lastMessage,
  });

  factory ChatWorkspaceSummaryModel.fromJson(Map<String, dynamic> json) {
    final lastMessage = json['lastMessage'] as Map?;
    return ChatWorkspaceSummaryModel(
      workspace: ChatWorkspaceModel.fromJson(
        json['workspace'] as Map<String, dynamic>? ?? const {},
      ),
      total: json['total'] as int? ?? 0,
      awaiting: json['awaiting'] as int? ?? 0,
      mentioned: json['mentioned'] as int? ?? 0,
      unread: json['unread'] as int? ?? 0,
      attention: json['attention'] as int? ?? 0,
      lastMessage: lastMessage != null
          ? ChatMessageModel.fromJson(
              Map<String, dynamic>.from(lastMessage),
            )
          : null,
    );
  }
}
