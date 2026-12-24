import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/chat_message_model.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_bottom_sheet.dart';

/// Danh sách người đã thả reaction vào một tin.
class MessageReactionsSheet extends StatelessWidget {
  final List<ChatReactionModel> reactions;
  final String Function(ChatReactionModel reaction) nameOf;

  const MessageReactionsSheet({
    super.key,
    required this.reactions,
    required this.nameOf,
  });

  static Future<void> show(
    BuildContext context, {
    required List<ChatReactionModel> reactions,
    required String Function(ChatReactionModel reaction) nameOf,
  }) {
    return AppBottomSheet.show<void>(
      context,
      title: t('chatReactions'),
      builder: (_) =>
          MessageReactionsSheet(reactions: reactions, nameOf: nameOf),
    );
  }

  Widget _buildReaction(ChatReactionModel reaction) {
    final name = nameOf(reaction);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          AppAvatar(initials: name.characters.first, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: FontSizes.standard,
                fontWeight: FontWeight.w600,
                color: DefaultColors.textPrimary,
              ),
            ),
          ),
          Text(reaction.emoji, style: const TextStyle(fontSize: 22)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      children: reactions.map(_buildReaction).toList(),
    );
  }
}
