import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/chat_message_model.dart';

class ChatFormatter {
  ChatFormatter._();

  /// Tên người gửi phía khu trọ, ví dụ "Lan · Nhà trọ A".
  static String senderName(ChatMessageModel message, String workspaceName) =>
      sideName(
        message.senderName,
        workspaceName,
        isOwner: message.senderRole == ChatSenderRole.landlord,
      );

  /// Tên một người phía khu trọ: chủ trọ hiện tên riêng, nhân sự kèm tên khu trọ.
  static String sideName(
    String? name,
    String workspaceName, {
    required bool isOwner,
  }) {
    final trimmed = name?.trim() ?? '';
    if (isOwner) return trimmed.isEmpty ? workspaceName : trimmed;
    return '${memberName(trimmed)} · $workspaceName';
  }

  static String tenantName(String? name) {
    final trimmed = name?.trim() ?? '';
    return trimmed.isEmpty ? t('chatUnnamedTenant') : trimmed;
  }

  static String memberName(String? name) {
    final trimmed = name?.trim() ?? '';
    return trimmed.isEmpty ? t('chatStaff') : trimmed;
  }

  /// Tên hiện trong chat nội bộ, không kèm tên khu trọ.
  static String internalName(String? name, {required bool isOwner}) {
    final trimmed = name?.trim() ?? '';
    return isOwner && trimmed.isEmpty ? t('chatOwnerBadge') : memberName(trimmed);
  }

  /// Đứng trước ghi chú nội bộ ở những chỗ chỉ hiện được một dòng chữ.
  static const String noteMark = '🔒';

  static final RegExp _mentionToken = RegExp(r'@\[([0-9a-fA-F-]{36})\]');

  static String mentionToken(String userId) => '@[$userId]';

  static String mentionLabel(ChatMentionModel mention) =>
      '@${mention.isOwner ? t('chatMentionOwner') : memberName(mention.name)}';

  /// Tách [content] thành từng đoạn, token nhắc người có trong [mentions] được thay bằng tên.
  static List<({String text, bool isMention})> splitMentions(
    String content,
    List<ChatMentionModel> mentions,
  ) {
    final parts = <({String text, bool isMention})>[];
    var offset = 0;
    for (final match in _mentionToken.allMatches(content)) {
      final userId = match.group(1)!.toLowerCase();
      final mention = mentions.where((m) => m.userId == userId).firstOrNull;
      if (mention == null) continue;
      parts
        ..add((text: content.substring(offset, match.start), isMention: false))
        ..add((text: mentionLabel(mention), isMention: true));
      offset = match.end;
    }
    return parts..add((text: content.substring(offset), isMention: false));
  }

  /// Nội dung tin hệ thống phía khu trọ nhìn thấy.
  static String workspaceSystemText(ChatMessageModel message) {
    final key = switch (message.systemEvent) {
      ChatSystemEvent.joined => 'chatSystemJoined',
      ChatSystemEvent.added => 'chatSystemAdded',
      ChatSystemEvent.left => 'chatSystemLeft',
      ChatSystemEvent.removed => 'chatSystemRemoved',
      ChatSystemEvent.pinned || ChatSystemEvent.unpinned || null => null,
    };
    if (key != null) {
      return t(key, {'name': memberName(message.systemTargetName)});
    }
    return _pinText(
      message,
      message.systemTargetRole == ChatSenderRole.tenant
          ? tenantName(message.systemTargetName)
          : memberName(message.systemTargetName),
    );
  }

  /// Rỗng nếu không phải tin báo ghim hoặc bỏ ghim.
  static String _pinText(ChatMessageModel message, String name) {
    if (message.systemEvent == ChatSystemEvent.unpinned) {
      return t('chatSystemUnpinned', {'name': name});
    }
    if (message.systemEvent != ChatSystemEvent.pinned) return '';
    final pinned = message.replyTo;
    if (pinned == null || pinned.isRecalled) {
      return t('chatSystemPinned', {'name': name});
    }
    return t('chatSystemPinnedContent', {
      'name': name,
      'content': contentPreview(pinned),
    });
  }

  /// Nội dung tin hệ thống người thuê nhìn thấy.
  static String systemText(ChatMessageModel message, String workspaceName) {
    if (message.systemEvent != ChatSystemEvent.joined) {
      return _pinText(
        message,
        message.systemTargetRole == ChatSenderRole.tenant
            ? t('chatYouName')
            : sideName(
                message.systemTargetName,
                workspaceName,
                isOwner: message.systemTargetRole == ChatSenderRole.landlord,
              ),
      );
    }
    return t('chatSystemJoinedTenant', {
      'name': memberName(message.systemTargetName),
      'workspace': workspaceName,
    });
  }

  /// Dòng xem trước tin cuối trong danh sách của người thuê.
  static String preview(ChatMessageModel? message, String workspaceName) {
    if (message == null) return '';
    if (message.type == ChatMessageType.system) {
      return systemText(message, workspaceName);
    }
    final content = contentPreview(message);
    return message.senderRole == ChatSenderRole.tenant
        ? t('chatYou', {'content': content})
        : content;
  }

  /// Dòng xem trước tin cuối trong danh sách của khu trọ.
  static String workspacePreview(
    ChatMessageModel? message,
    String? currentUserId,
  ) {
    if (message == null) return '';
    if (message.type == ChatMessageType.system) {
      return workspaceSystemText(message);
    }
    final content = contentPreview(message);
    if (message.senderRole == ChatSenderRole.tenant) return content;
    final preview = message.senderId == currentUserId
        ? t('chatYou', {'content': content})
        : '${memberName(message.senderName)}: $content';
    return message.isInternal ? '$noteMark $preview' : preview;
  }

  /// Dòng xem trước trên thẻ khu trọ: như [workspacePreview] nhưng kèm tên người thuê.
  static String workspaceCardPreview(
    ChatMessageModel? message,
    String? currentUserId,
  ) {
    final preview = workspacePreview(message, currentUserId);
    return message?.senderRole == ChatSenderRole.tenant
        ? '${tenantName(message?.senderName)}: $preview'
        : preview;
  }

  /// Dòng xem trước tin cuối trong danh sách nội bộ; cuộc 1-1 không cần tên người gửi.
  static String internalPreview(
    ChatMessageModel? message,
    String? currentUserId, {
    required bool isGroup,
  }) {
    if (message == null) return '';
    if (message.type == ChatMessageType.system) {
      return workspaceSystemText(message);
    }
    final content = contentPreview(message);
    if (message.senderId == currentUserId) {
      return t('chatYou', {'content': content});
    }
    if (!isGroup) return content;
    final name = internalName(
      message.senderName,
      isOwner: message.senderRole == ChatSenderRole.landlord,
    );
    return '$name: $content';
  }

  /// Phần chữ của tin, token nhắc người được thay bằng tên.
  static String plainText(ChatMessageModel message) => splitMentions(
    message.content ?? '',
    message.mentions,
  ).map((part) => part.text).join();

  /// Nội dung tin rút gọn thành một dòng chữ, không kèm tên người gửi.
  static String contentPreview(ChatMessageModel message) {
    if (message.isRecalled) return t('chatRecalled');
    if (message.type == ChatMessageType.listing) {
      return '[${t('chatListingCard')}] ${message.listing?.title ?? ''}'.trim();
    }
    final content = message.content ?? '';
    if (message.images.isNotEmpty && content.isEmpty) {
      return t('chatSentImages', {'count': '${message.images.length}'});
    }
    return plainText(message);
  }
}
