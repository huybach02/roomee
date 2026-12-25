import 'dart:io';

import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/models/chat_message_model.dart';
import 'package:roomee/core/widgets/app_segmented_select.dart';
import 'package:roomee/features/chat/presentation/widgets/chat_composer.dart';

/// Ô nhập phía khu trọ: trả lời khách hoặc viết ghi chú nội bộ.
///
/// Mỗi chế độ có ô nhập và bản nháp riêng, để không lỡ tay gửi ghi chú đang viết dở cho khách.
class WorkspaceComposer extends StatelessWidget {
  final bool isNoteMode;
  final ValueChanged<bool> onModeChanged;
  final void Function(
    String content,
    List<ChatMentionModel> mentions,
    List<File> images, {
    bool isInternal,
  })
  onSend;
  final VoidCallback onTyping;
  final Future<List<ChatMentionModel>> Function() loadMentionables;
  final Widget? replyQuote;
  final Widget? noteQuote;

  const WorkspaceComposer({
    super.key,
    required this.isNoteMode,
    required this.onModeChanged,
    required this.onSend,
    required this.onTyping,
    required this.loadMentionables,
    this.replyQuote,
    this.noteQuote,
  });

  Widget _buildComposer({required bool isNote}) {
    final isActive = isNote == isNoteMode;
    return Offstage(
      offstage: !isActive,
      child: ChatComposer(
        isNote: isNote,
        isActive: isActive,
        // Viết ghi chú thì không báo, để khách không biết là có ghi chú.
        onTyping: isNote ? null : onTyping,
        loadMentionables: loadMentionables,
        replyQuote: isNote ? noteQuote : replyQuote,
        onSend: (content, mentions, images) =>
            onSend(content, mentions, images, isInternal: isNote),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          color: isNoteMode ? DefaultColors.note : DefaultColors.white,
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
          child: AppSegmentedSelect<bool>(
            selected: isNoteMode,
            options: [
              AppSelectOption(value: false, label: t('chatReplyTenant')),
              AppSelectOption(value: true, label: t('chatNote')),
            ],
            onChanged: onModeChanged,
          ),
        ),
        _buildComposer(isNote: false),
        _buildComposer(isNote: true),
      ],
    );
  }
}
