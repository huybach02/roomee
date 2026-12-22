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
    return '${name.isEmpty ? t('chatStaff') : name} · $workspaceName';
  }

  /// Nội dung tin hệ thống người thuê nhìn thấy.
  static String systemText(ChatMessageModel message, String workspaceName) {
    if (message.systemEvent != ChatSystemEvent.joined) return '';
    final name = message.systemTargetName?.trim() ?? '';
    return t('chatSystemJoinedTenant', {
      'name': name.isEmpty ? t('chatStaff') : name,
      'workspace': workspaceName,
    });
  }

  /// Dòng xem trước tin cuối trong danh sách của người thuê.
  static String preview(ChatMessageModel? message, String workspaceName) {
    if (message == null) return '';
    if (message.type == ChatMessageType.system) {
      return systemText(message, workspaceName);
    }
    final content = message.type == ChatMessageType.listing
        ? '[${t('chatListingCard')}] ${message.listing?.title ?? ''}'.trim()
        : message.content ?? '';
    return message.senderRole == ChatSenderRole.tenant
        ? t('chatYou', {'content': content})
        : content;
  }
}
