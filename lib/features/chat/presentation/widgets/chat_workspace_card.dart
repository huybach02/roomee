import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/models/conversation_model.dart';
import 'package:roomee/features/chat/chat_formatter.dart';
import 'package:roomee/utils/function_helper.dart';

/// Thẻ khu trọ kèm tin cuối và các badge cần chú ý; bấm badge để mở danh sách đã lọc sẵn.
class ChatWorkspaceCard extends StatelessWidget {
  final ChatWorkspaceSummaryModel summary;
  final String? currentUserId;
  final ValueChanged<ConversationFilter> onOpen;

  const ChatWorkspaceCard({
    super.key,
    required this.summary,
    this.currentUserId,
    required this.onOpen,
  });

  Widget _buildBadge(
    String labelKey,
    int count,
    ConversationFilter filter,
    Color color,
  ) {
    if (count <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(right: 6, bottom: 6),
      child: InkWell(
        onTap: () => onOpen(filter),
        borderRadius: BorderRadius.circular(6),
        child: AppBadge(
          text: '${t(labelKey)} $count',
          color: color,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final workspace = summary.workspace;
    final lastMessage = summary.lastMessage;
    final preview = ChatFormatter.workspacePreview(lastMessage, currentUserId);
    final time = FunctionHelper.formatTimeOrDate(lastMessage?.createdAt);
    final hasAttentionBadges =
        summary.unread > 0 || summary.mentioned > 0 || summary.awaiting > 0;

    return Material(
      color: DefaultColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: DefaultColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onOpen(ConversationFilter.all),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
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
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            workspace.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: FontSizes.standardUp,
                              fontWeight: summary.unread > 0
                                  ? FontWeight.bold
                                  : FontWeight.w600,
                              color: DefaultColors.textPrimary,
                            ),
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
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        if (workspace.code.isNotEmpty) ...[
                          AppBadge(
                            text: workspace.code,
                            colorHex: workspace.color,
                            uppercase: true,
                          ),
                          const SizedBox(width: 6),
                        ],
                        Expanded(
                          child: Text(
                            preview.isEmpty
                                ? t('chatWorkspaceNoMessage')
                                : preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: FontSizes.small,
                              fontWeight: summary.unread > 0
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                              color: summary.unread > 0
                                  ? DefaultColors.textPrimary
                                  : DefaultColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (hasAttentionBadges) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        children: [
                          _buildBadge(
                            'chatCounterUnread',
                            summary.unread,
                            ConversationFilter.unread,
                            DefaultColors.danger,
                          ),
                          _buildBadge(
                            'chatCounterMentioned',
                            summary.mentioned,
                            ConversationFilter.mentioned,
                            DefaultColors.secondary,
                          ),
                          _buildBadge(
                            'chatCounterAwaiting',
                            summary.awaiting,
                            ConversationFilter.awaiting,
                            DefaultColors.warning,
                          ),
                        ],
                      ),
                    ],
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
