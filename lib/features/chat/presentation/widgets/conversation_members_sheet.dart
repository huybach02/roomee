import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_bottom_sheet.dart';
import 'package:roomee/core/widgets/app_button.dart';
import 'package:roomee/features/chat/chat_formatter.dart';
import 'package:roomee/features/chat/data/models/conversation_model.dart';

/// Thao tác người dùng chọn: gỡ [removed], hoặc tự rời khi [removed] là null.
class ConversationMembersResult {
  final ConversationMemberModel? removed;

  const ConversationMembersResult({this.removed});
}

class ConversationMembersSheet extends StatelessWidget {
  final WorkspaceConversationDetailModel detail;
  final bool canRemove;

  const ConversationMembersSheet({
    super.key,
    required this.detail,
    required this.canRemove,
  });

  static Future<ConversationMembersResult?> show(
    BuildContext context, {
    required WorkspaceConversationDetailModel detail,
    required bool canRemove,
  }) {
    return AppBottomSheet.show<ConversationMembersResult>(
      context,
      title: t('chatMembers'),
      builder: (_) =>
          ConversationMembersSheet(detail: detail, canRemove: canRemove),
    );
  }

  Widget _buildMember(BuildContext context, ConversationMemberModel member) {
    final name = ChatFormatter.memberName(member.name);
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
          if (member.isOwner)
            AppBadge(
              text: t('chatOwnerBadge'),
              color: DefaultColors.secondary,
            )
          else if (member.isAssigned)
            AppBadge(text: t('chatAssignedBadge'), color: DefaultColors.info),
          if (canRemove && !member.isOwner)
            IconButton(
              icon: const Icon(
                Icons.person_remove_outlined,
                color: DefaultColors.danger,
              ),
              tooltip: t('chatRemoveMember'),
              onPressed: () => Navigator.of(
                context,
              ).pop(ConversationMembersResult(removed: member)),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final members = detail.members;
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      children: [
        if (members.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              t('chatMembersEmpty'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: FontSizes.standard,
                color: DefaultColors.textSecondary,
              ),
            ),
          ),
        for (final member in members) _buildMember(context, member),
        if (detail.canLeave) ...[
          const SizedBox(height: 12),
          AppButton(
            text: t('chatLeave'),
            type: AppButtonType.outline,
            onPressed: () =>
                Navigator.of(context).pop(const ConversationMembersResult()),
          ),
        ],
      ],
    );
  }
}
