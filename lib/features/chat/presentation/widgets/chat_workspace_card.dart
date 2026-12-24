import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/models/conversation_model.dart';
import 'package:roomee/features/chat/chat_formatter.dart';
import 'package:roomee/utils/function_helper.dart';

/// Thẻ khu trọ kèm tin cuối và số cuộc trò chuyện cần xử lý.
class ChatWorkspaceCard extends StatelessWidget {
  final ChatWorkspaceSummaryModel summary;
  final String? currentUserId;
  final VoidCallback onTap;

  const ChatWorkspaceCard({
    super.key,
    required this.summary,
    this.currentUserId,
    required this.onTap,
  });

  Widget _buildTitleRow() {
    final workspace = summary.workspace;
    final time = FunctionHelper.formatTimeOrDate(
      summary.lastMessage?.createdAt,
    );
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: Text(
                  workspace.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: FontSizes.standardUp,
                    fontWeight: summary.unread > 0
                        ? FontWeight.bold
                        : FontWeight.w500,
                    color: DefaultColors.textPrimary,
                  ),
                ),
              ),
              if (workspace.code.isNotEmpty)
                Text(
                  ' · ${workspace.code}',
                  style: const TextStyle(
                    fontSize: FontSizes.small,
                    color: DefaultColors.textSecondary,
                  ),
                ),
            ],
          ),
        ),
        if (time != null) ...[
          const SizedBox(width: 8),
          Text(
            time,
            style: const TextStyle(
              fontSize: FontSizes.small,
              color: DefaultColors.textHint,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPreviewRow() {
    final isUnread = summary.unread > 0;
    final attention = summary.attention;
    final preview = ChatFormatter.workspaceCardPreview(
      summary.lastMessage,
      currentUserId,
    );
    return Row(
      children: [
        Expanded(
          child: Text(
            preview.isEmpty ? t('chatWorkspaceNoMessage') : preview,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: FontSizes.standard,
              fontWeight: isUnread ? FontWeight.w600 : FontWeight.normal,
              color: isUnread
                  ? DefaultColors.textPrimary
                  : DefaultColors.textSecondary,
            ),
          ),
        ),
        if (attention > 0)
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Badge(
              backgroundColor: DefaultColors.danger,
              label: Text(attention > 99 ? '99+' : '$attention'),
            ),
          )
        else if (isUnread)
          const Padding(
            padding: EdgeInsets.only(left: 8),
            child: Badge(
              backgroundColor: DefaultColors.secondary,
              smallSize: 8,
            ),
          ),
      ],
    );
  }

  Widget _buildCounters() {
    return Text.rich(
      TextSpan(
        children: [
          if (summary.awaiting > 0)
            TextSpan(
              text: t('chatSummaryAwaiting', {'count': '${summary.awaiting}'}),
              style: const TextStyle(color: DefaultColors.warning),
            ),
          if (summary.awaiting > 0 && summary.mentioned > 0)
            const TextSpan(text: ' · '),
          if (summary.mentioned > 0)
            TextSpan(
              text: t('chatSummaryMentioned', {
                'count': '${summary.mentioned}',
              }),
              style: const TextStyle(color: DefaultColors.secondary),
            ),
        ],
      ),
      style: const TextStyle(
        fontSize: FontSizes.small,
        fontWeight: FontWeight.w600,
        color: DefaultColors.textHint,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final workspace = summary.workspace;
    return Material(
      color: DefaultColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: DefaultColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              AppAvatar(
                iconKey: workspace.icon,
                colorHex: workspace.color,
                fallbackIcon: Icons.apartment_rounded,
                size: 44,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    _buildTitleRow(),
                    _buildPreviewRow(),
                    if (summary.awaiting > 0 || summary.mentioned > 0)
                      _buildCounters(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
