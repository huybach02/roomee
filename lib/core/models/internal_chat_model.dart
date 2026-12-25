import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/chat_message_model.dart';
import 'package:roomee/core/models/conversation_model.dart';

enum InternalUserState {
  active('active'),
  onLeave('on_leave', 'chatInternalOnLeave'),
  locked('locked', 'chatInternalLocked'),
  left('left', 'chatInternalLeft');

  final String value;
  final String? labelKey;
  const InternalUserState(this.value, [this.labelKey]);

  static InternalUserState fromValue(String? value) =>
      values.firstWhere((e) => e.value == value, orElse: () => active);
}

/// Chủ trọ hoặc nhân sự trong chat nội bộ.
class InternalUserModel {
  final String userId;
  final String? name;
  final String? avatarUrl;
  final bool isOwner;
  final String? roleName;

  /// Người của khu trọ khác, đang có vai trò tạm ở đây.
  final bool isTemporary;
  final InternalUserState state;

  const InternalUserModel({
    required this.userId,
    this.name,
    this.avatarUrl,
    this.isOwner = false,
    this.roleName,
    this.isTemporary = false,
    this.state = InternalUserState.active,
  });

  String get displayName {
    final trimmed = name?.trim() ?? '';
    if (trimmed.isNotEmpty) return trimmed;
    return t(isOwner ? 'chatOwnerBadge' : 'chatStaff');
  }

  String? get roleLabel => isOwner ? t('chatOwnerBadge') : roleName;

  factory InternalUserModel.fromJson(Map<String, dynamic> json) {
    return InternalUserModel(
      userId: json['userId']?.toString() ?? '',
      name: json['name'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      isOwner: json['isOwner'] as bool? ?? false,
      roleName: json['roleName'] as String?,
      isTemporary: json['isTemporary'] as bool? ?? false,
      state: InternalUserState.fromValue(json['state'] as String?),
    );
  }
}

/// Phần tin nhắn của một dòng trong danh sách nội bộ.
class InternalThreadModel {
  /// null nếu chưa mở lần nào.
  final String? conversationId;
  final ChatMessageModel? lastMessage;
  final int unreadCount;

  const InternalThreadModel({
    this.conversationId,
    this.lastMessage,
    this.unreadCount = 0,
  });

  factory InternalThreadModel.fromJson(Map<String, dynamic> json) {
    final lastMessage = json['lastMessage'] as Map<String, dynamic>?;
    return InternalThreadModel(
      conversationId: json['conversationId'] as String?,
      lastMessage: lastMessage != null
          ? ChatMessageModel.fromJson(lastMessage)
          : null,
      unreadCount: json['unreadCount'] as int? ?? 0,
    );
  }
}

/// Nhóm chung và mọi người của một khu trọ.
class InternalChatWorkspaceModel {
  final ChatWorkspaceModel workspace;
  final InternalThreadModel group;
  final List<({InternalUserModel user, InternalThreadModel thread})> people;

  const InternalChatWorkspaceModel({
    required this.workspace,
    this.group = const InternalThreadModel(),
    this.people = const [],
  });

  factory InternalChatWorkspaceModel.fromJson(Map<String, dynamic> json) {
    return InternalChatWorkspaceModel(
      workspace: ChatWorkspaceModel.fromJson(
        json['workspace'] as Map<String, dynamic>? ?? const {},
      ),
      group: InternalThreadModel.fromJson(
        json['group'] as Map<String, dynamic>? ?? const {},
      ),
      people: [
        for (final item in json['people'] as List<dynamic>? ?? [])
          (
            user: InternalUserModel.fromJson(item as Map<String, dynamic>),
            thread: InternalThreadModel.fromJson(item),
          ),
      ],
    );
  }
}

/// Thông tin một cuộc trò chuyện nội bộ đang mở.
class InternalConversationModel {
  final String id;
  final bool isGroup;
  final ChatWorkspaceModel workspace;
  final List<InternalUserModel> members;
  final bool canSend;

  const InternalConversationModel({
    required this.id,
    required this.isGroup,
    required this.workspace,
    this.members = const [],
    this.canSend = false,
  });

  InternalUserModel? memberOf(String? userId) =>
      members.where((member) => member.userId == userId).firstOrNull;

  /// Người còn lại của cuộc 1-1, null với nhóm chung.
  InternalUserModel? partnerOf(String? userId) => isGroup
      ? null
      : members.where((member) => member.userId != userId).firstOrNull;

  factory InternalConversationModel.fromJson(Map<String, dynamic> json) {
    return InternalConversationModel(
      id: json['id']?.toString() ?? '',
      isGroup: json['type'] == 'internal_group',
      workspace: ChatWorkspaceModel.fromJson(
        json['workspace'] as Map<String, dynamic>? ?? const {},
      ),
      members: (json['members'] as List<dynamic>? ?? [])
          .map((e) => InternalUserModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      canSend: json['canSend'] as bool? ?? false,
    );
  }
}
