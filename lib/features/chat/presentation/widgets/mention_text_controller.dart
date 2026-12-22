import 'dart:math';

import 'package:flutter/material.dart';
import 'package:roomee/core/configs/app_theme.dart';
import 'package:roomee/features/chat/chat_formatter.dart';
import 'package:roomee/features/chat/data/models/chat_message_model.dart';

typedef _MentionBlock = ({int start, int end, ChatMentionModel mention});

/// Ô nhập có các khối nhắc tên: xoá một phần khối là xoá cả khối.
class MentionTextController extends TextEditingController {
  /// Theo thứ tự xuất hiện trong [text].
  List<_MentionBlock> _blocks = const [];

  List<ChatMentionModel> get mentions => [
    for (final block in _blocks) block.mention,
  ];

  /// Nội dung gửi lên server, mỗi khối được thay bằng token.
  String get encodedText {
    final buffer = StringBuffer();
    var offset = 0;
    for (final block in _blocks) {
      buffer
        ..write(text.substring(offset, block.start))
        ..write(ChatFormatter.mentionToken(block.mention.userId));
      offset = block.end;
    }
    buffer.write(text.substring(offset));
    return buffer.toString();
  }

  /// Vị trí ký tự "@" của từ đang gõ để gợi ý, null nếu không phải đang nhắc ai.
  int? get _triggerIndex {
    if (!selection.isValid || !selection.isCollapsed) return null;
    final cursor = selection.end;
    final index = text.substring(0, cursor).lastIndexOf('@');
    if (index < 0) return null;
    if (index > 0 && text[index - 1].trim().isNotEmpty) return null;
    if (text.substring(index, cursor).contains('\n')) return null;
    if (_blocks.any((b) => b.start <= index && index < b.end)) return null;
    return index;
  }

  /// Chữ đang gõ sau "@".
  String? get mentionQuery {
    final index = _triggerIndex;
    return index == null ? null : text.substring(index + 1, selection.end);
  }

  /// Thay chữ đang gõ sau "@" bằng khối nhắc [mention].
  void insertMention(ChatMentionModel mention) {
    final start = _triggerIndex;
    if (start == null) return;
    final label = ChatFormatter.mentionLabel(mention);
    final cursor = selection.end;
    value = TextEditingValue(
      text: text.replaceRange(start, cursor, '$label '),
      selection: TextSelection.collapsed(offset: start + label.length + 1),
    );
    _blocks = [
      ..._blocks,
      (start: start, end: start + label.length, mention: mention),
    ]..sort((a, b) => a.start.compareTo(b.start));
    notifyListeners();
  }

  @override
  set value(TextEditingValue newValue) {
    super.value = _blocks.isEmpty || newValue.text == text
        ? newValue
        : _applyEdit(newValue);
  }

  /// Dời các khối theo phần văn bản vừa đổi.
  TextEditingValue _applyEdit(TextEditingValue next) {
    final oldText = text;
    final newText = next.text;

    // Phần sau con trỏ không đổi, nhờ vậy phân biệt được khi các ký tự kề nhau giống nhau.
    final cursor = next.selection.isValid ? next.selection.end : newText.length;
    final maxSuffix = min(newText.length - cursor, oldText.length);
    var suffix = 0;
    while (suffix < maxSuffix &&
        oldText[oldText.length - 1 - suffix] ==
            newText[newText.length - 1 - suffix]) {
      suffix++;
    }
    final maxPrefix = min(oldText.length, newText.length) - suffix;
    var prefix = 0;
    while (prefix < maxPrefix && oldText[prefix] == newText[prefix]) {
      prefix++;
    }

    var start = prefix;
    var end = oldText.length - suffix;
    final inserted = newText.substring(prefix, newText.length - suffix);

    bool isTouched(_MentionBlock b) => b.start < end && start < b.end;
    final touched = _blocks.where(isTouched).toList();
    final removesBlock = inserted.isEmpty && touched.isNotEmpty;
    if (removesBlock) {
      start = min(start, touched.first.start);
      end = max(end, touched.last.end);
    }

    final shift = inserted.length - (end - start);
    // Khối bị sửa chữ bên trong không còn trong danh sách, trở thành chữ thường.
    _blocks = [
      for (final b in _blocks)
        if (b.end <= start)
          b
        else if (b.start >= end)
          (start: b.start + shift, end: b.end + shift, mention: b.mention),
    ];
    if (!removesBlock) return next;
    return TextEditingValue(
      text: oldText.replaceRange(start, end, ''),
      selection: TextSelection.collapsed(offset: start),
    );
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (_blocks.isEmpty) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }

    final children = <TextSpan>[];
    var offset = 0;
    for (final block in _blocks) {
      children
        ..add(TextSpan(text: text.substring(offset, block.start)))
        ..add(
          TextSpan(
            text: text.substring(block.start, block.end),
            style: const TextStyle(
              color: DefaultColors.secondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      offset = block.end;
    }
    children.add(TextSpan(text: text.substring(offset)));
    return TextSpan(style: style, children: children);
  }
}
