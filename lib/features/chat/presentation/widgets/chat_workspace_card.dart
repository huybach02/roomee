import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/features/chat/data/models/conversation_model.dart';

/// Thẻ khu trọ kèm 4 bộ đếm, bấm vào bộ đếm để mở danh sách đã lọc sẵn.
class ChatWorkspaceCard extends StatelessWidget {
  final ChatWorkspaceSummaryModel summary;
  final ValueChanged<ConversationFilter> onOpen;

  const ChatWorkspaceCard({
    super.key,
    required this.summary,
    required this.onOpen,
  });

  Widget _buildCounter(
    String labelKey,
    int count,
    ConversationFilter filter, {
    Color highlight = DefaultColors.primary,
  }) {
    return Expanded(
      child: InkWell(
        onTap: () => onOpen(filter),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
          child: Column(
            children: [
              Text(
                '$count',
                style: TextStyle(
                  fontSize: FontSizes.standardUp,
                  fontWeight: FontWeight.bold,
                  color: count > 0 ? highlight : DefaultColors.textHint,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                t(labelKey),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: FontSizes.small,
                  color: DefaultColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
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
        onTap: () => onOpen(ConversationFilter.all),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                children: [
                  AppAvatar(
                    iconKey: workspace.icon,
                    colorHex: workspace.color,
                    fallbackIcon: Icons.apartment_rounded,
                    size: 44,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      workspace.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: FontSizes.standardUp,
                        fontWeight: FontWeight.bold,
                        color: DefaultColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppBadge(
                    text: workspace.code,
                    colorHex: workspace.color,
                    uppercase: true,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildCounter(
                    'chatCounterTotal',
                    summary.total,
                    ConversationFilter.all,
                  ),
                  _buildCounter(
                    'chatCounterAwaiting',
                    summary.awaiting,
                    ConversationFilter.awaiting,
                    highlight: DefaultColors.warning,
                  ),
                  _buildCounter(
                    'chatCounterMentioned',
                    summary.mentioned,
                    ConversationFilter.mentioned,
                    highlight: DefaultColors.secondary,
                  ),
                  _buildCounter(
                    'chatCounterUnread',
                    summary.unread,
                    ConversationFilter.unread,
                    highlight: DefaultColors.danger,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
