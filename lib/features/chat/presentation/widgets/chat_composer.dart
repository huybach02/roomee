import 'dart:io';

import 'package:emoji_picker_flutter/emoji_picker_flutter.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/core/validation/app_validators.dart';
import 'package:roomee/core/widgets/app_avatar.dart';
import 'package:roomee/core/widgets/app_badge.dart';
import 'package:roomee/core/widgets/app_image_picker.dart';
import 'package:roomee/core/widgets/app_notification.dart';
import 'package:roomee/core/widgets/app_text_field.dart';
import 'package:roomee/features/chat/chat_formatter.dart';
import 'package:roomee/core/models/chat_message_model.dart';
import 'package:roomee/features/chat/presentation/widgets/listing_card_bubble.dart';
import 'package:roomee/features/chat/presentation/widgets/mention_text_controller.dart';
import 'package:roomee/utils/constanst.dart';
import 'package:roomee/utils/function_helper.dart';

/// Ô nhập tin nhắn kèm ảnh, emoji, thẻ tin đăng chờ gửi và gợi ý nhắc tên khi gõ "@".
class ChatComposer extends StatefulWidget {
  final void Function(
    String content,
    List<ChatMentionModel> mentions,
    List<File> images,
  )
  onSend;
  /// Gọi mỗi khi nội dung đổi và không rỗng.
  final VoidCallback? onTyping;
  final ListingCardModel? attachedListing;
  final VoidCallback? onRemoveListing;

  /// Khung trích tin đang được trả lời.
  final Widget? replyQuote;

  /// null thì không có gợi ý nhắc tên.
  final Future<List<ChatMentionModel>> Function()? loadMentionables;
  final ImagePicker? imagePicker;

  /// Đang viết ghi chú nội bộ.
  final bool isNote;

  /// false khi ô nhập đang bị ẩn.
  final bool isActive;

  const ChatComposer({
    super.key,
    required this.onSend,
    this.onTyping,
    this.attachedListing,
    this.onRemoveListing,
    this.replyQuote,
    this.loadMentionables,
    this.imagePicker,
    this.isNote = false,
    this.isActive = true,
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
  String _lastText = '';

  final FocusNode _focusNode = FocusNode();
  late final ImagePicker _imagePicker = widget.imagePicker ?? ImagePicker();
  List<File> _images = const [];
  bool _isEmojiOpen = false;

  /// Giữ nguyên một đối tượng vì bảng emoji nạp lại từ đầu mỗi khi cấu hình đổi.
  late final Config _emojiConfig = Config(
    emojiViewConfig: EmojiViewConfig(
      backgroundColor: DefaultColors.white,
      noRecents: Text(
        t('chatEmojiNoRecent'),
        style: const TextStyle(
          fontSize: FontSizes.standard,
          color: DefaultColors.textHint,
        ),
      ),
    ),
    categoryViewConfig: const CategoryViewConfig(
      initCategory: Category.SMILEYS,
      extraTab: CategoryExtraTab.BACKSPACE,
      backgroundColor: DefaultColors.white,
      indicatorColor: DefaultColors.primary,
      iconColorSelected: DefaultColors.primary,
      backspaceColor: DefaultColors.primary,
    ),
    bottomActionBarConfig: const BottomActionBarConfig(enabled: false),
  );

  @override
  void initState() {
    super.initState();
    _controller.addListener(_notifyTyping);
    if (widget.loadMentionables != null) {
      _controller.addListener(_onTextChanged);
    }
  }

  @override
  void didUpdateWidget(ChatComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive && !widget.isActive) {
      _isEmojiOpen = false;
      _focusNode.unfocus();
    }
    if (oldWidget.replyQuote == null && widget.replyQuote != null) {
      _isEmojiOpen = false;
      _focusNode.requestFocus();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// Nghe controller thay vì ô nhập để tính cả emoji và tên được chèn vào.
  void _notifyTyping() {
    final text = _controller.text;
    if (text == _lastText) return;
    _lastText = text;
    if (text.trim().isNotEmpty) widget.onTyping?.call();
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
    widget.onSend(
      _controller.encodedText.trim(),
      _controller.mentions,
      _images,
    );
    _controller.clear();
    setState(() => _images = const []);
  }

  /// Có ảnh thì không bắt buộc nhập chữ.
  bool get _isSendable {
    final validate = _images.isEmpty ? _canSend : _maxLength;
    return validate(_controller.encodedText) == null;
  }

  Future<void> _pickImages() async {
    final remaining = chatImagesMax - _images.length;
    if (remaining <= 0) {
      AppNotification.showWarning(
        context,
        t('imagePickerMaxReached', {'max': '$chatImagesMax'}),
      );
      return;
    }

    final source = await AppImagePicker.chooseSource(context);
    if (source == null) return;
    const maxSize = 1600.0;
    final List<XFile> picked;
    if (source == ImageSource.gallery) {
      picked = await _imagePicker.pickMultiImage(
        // Thư viện không nhận limit nhỏ hơn 2.
        limit: remaining > 1 ? remaining : null,
        maxWidth: maxSize,
        maxHeight: maxSize,
        imageQuality: 85,
      );
    } else {
      final photo = await _imagePicker.pickImage(
        source: source,
        maxWidth: maxSize,
        maxHeight: maxSize,
        imageQuality: 85,
      );
      picked = [?photo];
    }
    if (!mounted) return;
    setState(
      () => _images = [
        ..._images,
        ...picked.take(remaining).map((file) => File(file.path)),
      ],
    );
  }

  void _toggleEmoji() {
    _isEmojiOpen ? _focusNode.requestFocus() : _focusNode.unfocus();
    setState(() => _isEmojiOpen = !_isEmojiOpen);
  }

  void _closeEmoji() {
    if (_isEmojiOpen) setState(() => _isEmojiOpen = false);
  }

  Widget _buildImage(File image) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.file(
            image,
            width: 72,
            height: 72,
            cacheWidth: 216,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const SizedBox.square(
              dimension: 72,
              child: Icon(
                Icons.broken_image_outlined,
                color: DefaultColors.textHint,
              ),
            ),
          ),
        ),
        Positioned(
          top: 2,
          right: 2,
          child: GestureDetector(
            onTap: () => setState(
              () => _images = _images.where((file) => file != image).toList(),
            ),
            child: const CircleAvatar(
              radius: 11,
              backgroundColor: Colors.black54,
              child: Icon(
                Icons.close_rounded,
                size: 16,
                color: DefaultColors.white,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildImages() {
    return Container(
      height: 72,
      margin: const EdgeInsets.only(bottom: 8),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _images.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, index) => _buildImage(_images[index]),
      ),
    );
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

    final composer = Container(
      decoration: BoxDecoration(
        color: widget.isNote ? DefaultColors.note : DefaultColors.white,
        border: const Border(top: BorderSide(color: DefaultColors.divider)),
      ),
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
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
          if (widget.isNote)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.lock_outline_rounded,
                    size: 14,
                    color: DefaultColors.warning,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      t('chatNotePrivacy'),
                      style: const TextStyle(
                        fontSize: FontSizes.small,
                        color: DefaultColors.warning,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (widget.replyQuote != null)
            Padding(
              padding: const EdgeInsets.only(left: 8, right: 8, bottom: 8),
              child: widget.replyQuote,
            ),
          if (_images.isNotEmpty) _buildImages(),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              IconButton(
                icon: const Icon(Icons.image_outlined),
                color: DefaultColors.primary,
                tooltip: t('chatAddImage'),
                onPressed: _pickImages,
              ),
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 140),
                  child: AppTextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    onTap: _closeEmoji,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _isEmojiOpen
                            ? Icons.keyboard_outlined
                            : Icons.emoji_emotions_outlined,
                      ),
                      color: DefaultColors.textSecondary,
                      tooltip: t('chatEmoji'),
                      onPressed: _toggleEmoji,
                    ),
                    hintText: t(
                      widget.isNote ? 'chatNoteHint' : 'chatInputHint',
                    ),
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
                  color: widget.isNote
                      ? DefaultColors.warning
                      : DefaultColors.primary,
                  disabledColor: DefaultColors.disabled,
                  onPressed: _isSendable ? _send : null,
                ),
              ),
            ],
          ),
          if (_isEmojiOpen)
            EmojiPicker(
              textEditingController: _controller,
              config: _emojiConfig,
            ),
        ],
      ),
    );

    // Nút back đóng bảng emoji trước khi thoát màn chat.
    return PopScope(
      canPop: !_isEmojiOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _closeEmoji();
      },
      child: composer,
    );
  }
}
