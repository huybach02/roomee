import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/widgets/app_badge.dart';

/// Một dòng trong danh sách cuộc trò chuyện.
class ConversationTile extends StatelessWidget {
  final Widget avatar;
  final String title;
  final String preview;
  final String? time;
  final bool isUnread;
  final bool isAwaitingReply;
  final bool isMentioned;

  /// Làm mờ khi khu trọ đã ngưng hoạt động.
  final bool isDimmed;
  final VoidCallback onTap;

  const ConversationTile({
    super.key,
    required this.avatar,
    required this.title,
    required this.preview,
    this.time,
    this.isUnread = false,
    this.isAwaitingReply = false,
    this.isMentioned = false,
    this.isDimmed = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Opacity(
        opacity: isDimmed ? 0.5 : 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              avatar,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: FontSizes.standardUp,
                              fontWeight: isUnread
                                  ? FontWeight.bold
                                  : FontWeight.w500,
                              color: DefaultColors.textPrimary,
                            ),
                          ),
                        ),
                        if (time != null) ...[
                          const SizedBox(width: 8),
                          Text(
                            time!,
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
                        Expanded(
                          child: Text(
                            preview,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: FontSizes.standard,
                              fontWeight: isUnread
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                              color: isUnread
                                  ? DefaultColors.textPrimary
                                  : DefaultColors.textSecondary,
                            ),
                          ),
                        ),
                        if (isMentioned)
                          const Padding(
                            padding: EdgeInsets.only(left: 8),
                            child: Icon(
                              Icons.alternate_email_rounded,
                              size: 16,
                              color: DefaultColors.secondary,
                            ),
                          ),
                        if (isAwaitingReply)
                          Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: AppBadge(
                              text: t('chatAwaitingLabel'),
                              color: DefaultColors.warning,
                            ),
                          ),
                        if (isUnread)
                          Container(
                            width: 8,
                            height: 8,
                            margin: const EdgeInsets.only(left: 8),
                            decoration: const BoxDecoration(
                              color: DefaultColors.secondary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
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
