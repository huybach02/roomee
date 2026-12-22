import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/features/chat/data/models/chat_message_model.dart';

class ChatFormatter {
  ChatFormatter._();

  /// Tên người gửi phía khu trọ, ví dụ "Lan · Nhà trọ A".
  static String senderName(ChatMessageModel message, String workspaceName) {
    final name = message.senderName?.trim() ?? '';
    if (message.senderRole == ChatSenderRole.landlord) {
      return name.isEmpty ? workspaceName : name;
    }
    return '${memberName(name)} · $workspaceName';
  }

  static String tenantName(String? name) {
    final trimmed = name?.trim() ?? '';
    return trimmed.isEmpty ? t('chatUnnamedTenant') : trimmed;
  }

  static String memberName(String? name) {
    final trimmed = name?.trim() ?? '';
    return trimmed.isEmpty ? t('chatStaff') : trimmed;
  }

  /// Nội dung tin hệ thống phía khu trọ nhìn thấy.
  static String workspaceSystemText(ChatMessageModel message) {
    final key = switch (message.systemEvent) {
      ChatSystemEvent.joined => 'chatSystemJoined',
      ChatSystemEvent.added => 'chatSystemAdded',
      ChatSystemEvent.left => 'chatSystemLeft',
      ChatSystemEvent.removed => 'chatSystemRemoved',
      null => null,
    };
    if (key == null) return '';
    return t(key, {'name': memberName(message.systemTargetName)});
  }

  /// Nội dung tin hệ thống người thuê nhìn thấy.
  static String systemText(ChatMessageModel message, String workspaceName) {
    if (message.systemEvent != ChatSystemEvent.joined) return '';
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
    final content = _content(message);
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
    final content = _content(message);
    if (message.senderRole == ChatSenderRole.tenant) return content;
    return message.senderId == currentUserId
        ? t('chatYou', {'content': content})
        : '${memberName(message.senderName)}: $content';
  }

  static String _content(ChatMessageModel message) =>
      message.type == ChatMessageType.listing
      ? '[${t('chatListingCard')}] ${message.listing?.title ?? ''}'.trim()
      : message.content ?? '';
}
