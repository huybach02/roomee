import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/validation/app_validators.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/chat/chat_formatter.dart';
import 'package:roomee/features/chat/data/models/chat_message_model.dart';
import 'package:roomee/features/chat/presentation/widgets/listing_card_bubble.dart';
import 'package:roomee/features/chat/presentation/widgets/mention_text_controller.dart';
import 'package:roomee/utils/function_helper.dart';

/// Ô nhập tin nhắn kèm thẻ tin đăng chờ gửi và gợi ý nhắc tên khi gõ "@".
class ChatComposer extends StatefulWidget {
  final void Function(String content, List<ChatMentionModel> mentions) onSend;
  final ListingCardModel? attachedListing;
  final VoidCallback? onRemoveListing;

  /// null thì không có gợi ý nhắc tên.
  final Future<List<ChatMentionModel>> Function()? loadMentionables;

  const ChatComposer({
    super.key,
    required this.onSend,
    this.attachedListing,
    this.onRemoveListing,
    this.loadMentionables,
  });

  @override
  State<ChatComposer> createState() => _ChatComposerState();
}

class _ChatComposerState extends State<ChatComposer> {
  static final _maxLength = Validators.maxLength(
    ValidationConfig.chatMessageMax,
  );
  static final _canSend = Validators.compose([
    Validators.required(),
    _maxLength,
  ]);

  final MentionTextController _controller = MentionTextController();
  List<ChatMentionModel> _mentionables = const [];
  bool _isMentioning = false;

  @override
  void initState() {
    super.initState();
    if (widget.loadMentionables != null) {
      _controller.addListener(_onTextChanged);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Tải lại mỗi lần bắt đầu gõ "@" vì thành viên và quyền có thể vừa đổi.
  void _onTextChanged() {
    final isMentioning = _controller.mentionQuery != null;
    if (isMentioning && !_isMentioning) _loadMentionables();
    _isMentioning = isMentioning;
  }

  Future<void> _loadMentionables() async {
    try {
      final mentionables = await widget.loadMentionables!();
      if (mounted) setState(() => _mentionables = mentionables);
    } catch (_) {
      // Không tải được thì vẫn gõ và gửi tin bình thường
    }
  }

  String _normalize(String input) =>
      FunctionHelper.stripDiacritics(input.toLowerCase()).replaceAll(' ', '');

  List<ChatMentionModel> _findSuggestions() {
    final query = _controller.mentionQuery;
    if (query == null) return const [];
    final keyword = _normalize(query);
    return _mentionables
        .where(
          (m) => _normalize(
            '${ChatFormatter.mentionLabel(m)} ${m.name ?? ''}',
          ).contains(keyword),
        )
        .toList();
  }

  void _send() {
    widget.onSend(_controller.encodedText.trim(), _controller.mentions);
    _controller.clear();
  }

  Widget _buildSuggestion(ChatMentionModel mention) {
    final name = ChatFormatter.memberName(mention.name);
    return InkWell(
      onTap: () => _controller.insertMention(mention),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            AppAvatar(initials: name.characters.first, size: 32),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: FontSizes.standard,
                  color: DefaultColors.textPrimary,
                ),
              ),
            ),
            if (mention.isOwner)
              AppBadge(
                text: t('chatOwnerBadge'),
                color: DefaultColors.secondary,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSuggestions() {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final suggestions = _findSuggestions();
        if (suggestions.isEmpty) return const SizedBox.shrink();
        return Container(
          constraints: const BoxConstraints(maxHeight: 180),
          padding: const EdgeInsets.only(right: 8, bottom: 8),
          child: Material(
            color: DefaultColors.white,
            child: ListView(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              children: suggestions.map(_buildSuggestion).toList(),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.attachedListing;

    return Container(
      decoration: const BoxDecoration(
        color: DefaultColors.white,
        border: Border(top: BorderSide(color: DefaultColors.divider)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.loadMentionables != null) _buildSuggestions(),
          if (listing != null)
            Padding(
              padding: const EdgeInsets.only(right: 8, bottom: 8),
              child: ListingCardBubble(
                listing: listing,
                onRemove: widget.onRemoveListing,
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 140),
                  child: AppTextField(
                    controller: _controller,
                    hintText: t('chatInputHint'),
                    maxLines: null,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    validator: (_) => _maxLength(_controller.encodedText),
                    autovalidateMode: AutovalidateMode.always,
                  ),
                ),
              ),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _controller,
                builder: (context, _, _) => IconButton(
                  icon: const Icon(Icons.send_rounded),
                  color: DefaultColors.primary,
                  disabledColor: DefaultColors.disabled,
                  onPressed: _canSend(_controller.encodedText) == null
                      ? _send
                      : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
