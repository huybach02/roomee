import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/validation/app_validators.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/chat/data/models/chat_message_model.dart';
import 'package:roomee/features/chat/presentation/widgets/listing_card_bubble.dart';

/// Ô nhập tin nhắn kèm thẻ tin đăng chờ gửi.
class ChatComposer extends StatefulWidget {
  final ValueChanged<String> onSend;
  final ListingCardModel? attachedListing;
  final VoidCallback? onRemoveListing;

  const ChatComposer({
    super.key,
    required this.onSend,
    this.attachedListing,
    this.onRemoveListing,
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

  final TextEditingController _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _send() {
    widget.onSend(_controller.text.trim());
    _controller.clear();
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
                    validator: _maxLength,
                    autovalidateMode: AutovalidateMode.always,
                  ),
                ),
              ),
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _controller,
                builder: (context, value, _) => IconButton(
                  icon: const Icon(Icons.send_rounded),
                  color: DefaultColors.primary,
                  disabledColor: DefaultColors.disabled,
                  onPressed: _canSend(value.text) == null ? _send : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
