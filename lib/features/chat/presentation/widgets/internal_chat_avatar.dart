import 'package:flutter/material.dart';
import 'package:roomee/core/models/internal_chat_model.dart';
import 'package:roomee/core/widgets/app_avatar.dart';

/// Avatar của một người trong chat nội bộ: ảnh thật, không có thì chữ cái đầu.
class InternalChatAvatar extends StatelessWidget {
  final String name;
  final String? imageUrl;
  final double size;

  const InternalChatAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.size = 48,
  });

  /// Avatar của nhóm chung.
  static Widget group(String? colorHex, {double size = 48}) => AppAvatar(
    icon: Icons.groups_rounded,
    colorHex: colorHex,
    size: size,
  );

  /// Avatar của cuộc trò chuyện: [partner] null là nhóm chung.
  static Widget of(
    InternalConversationModel conversation,
    InternalUserModel? partner, {
    double size = 48,
  }) => partner == null
      ? group(conversation.workspace.color, size: size)
      : InternalChatAvatar(
          name: partner.displayName,
          imageUrl: partner.avatarUrl,
          size: size,
        );

  @override
  Widget build(BuildContext context) {
    return AppAvatar(
      imageUrl: imageUrl,
      initials: name.characters.first,
      size: size,
    );
  }
}
