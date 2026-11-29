import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

class FunctionHelper {
  FunctionHelper._();

  static const String _diacriticsFrom =
      'àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵđ'
      'ÀÁẢÃẠĂẰẮẲẴẶÂẦẤẨẪẬÈÉẺẼẸÊỀẾỂỄỆÌÍỈĨỊÒÓỎÕỌÔỒỐỔỖỘƠỜỚỞỠỢÙÚỦŨỤƯỪỨỬỮỰỲÝỶỸỴĐ';
  static const String _diacriticsTo =
      'aaaaaaaaaaaaaaaaaeeeeeeeeeeeiiiiiooooooooooooooooouuuuuuuuuuuyyyyyd'
      'AAAAAAAAAAAAAAAAAEEEEEEEEEEEIIIIIOOOOOOOOOOOOOOOOOUUUUUUUUUUUYYYYYD';

  static String formatDateTime(
    DateTime? dateTime, {
    String pattern = 'dd/MM/yyyy HH:mm',
    String placeholder = '-',
  }) {
    if (dateTime == null) return placeholder;
    return DateFormat(pattern).format(dateTime);
  }

  static String formatDate(
    DateTime? dateTime, {
    String pattern = 'dd/MM/yyyy',
    String placeholder = '-',
  }) {
    if (dateTime == null) return placeholder;
    return DateFormat(pattern).format(dateTime);
  }

  /// Loại bỏ dấu tiếng Việt để phục vụ tìm kiếm không dấu và tạo mã viết tắt.
  static String stripDiacritics(String input) {
    final buffer = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      final idx = _diacriticsFrom.indexOf(ch);
      buffer.write(idx >= 0 ? _diacriticsTo[idx] : ch);
    }
    return buffer.toString();
  }

  /// Gợi ý mã kí hiệu viết hoa (A-Z, 0-9) từ tên, hỗ trợ chữ cái đầu và giữ nguyên cụm số.
  static String suggestShortCode(String name, {int maxLength = 6}) {
    final normalized = stripDiacritics(name).toUpperCase().trim();
    if (normalized.isEmpty) return '';

    final words = normalized
        .split(RegExp(r'[^A-Z0-9]+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return '';

    if (words.length == 1) {
      final w = words.first;
      return w.length <= maxLength ? w : w.substring(0, maxLength);
    }

    final buffer = StringBuffer();
    for (final w in words) {
      if (RegExp(r'^\d+$').hasMatch(w)) {
        buffer.write(w);
      } else {
        buffer.write(w[0]);
      }
      if (buffer.length >= maxLength) break;
    }

    final result = buffer.toString();
    if (result.length <= maxLength) return result;
    return result.substring(0, maxLength);
  }
}

/// Formatter tự động bỏ dấu, chuyển chữ hoa và giới hạn ký tự `A-Z`, `0-9`.
class UpperCaseAlphanumericFormatter extends TextInputFormatter {
  final int maxLength;

  const UpperCaseAlphanumericFormatter({this.maxLength = 6});

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final cleaned = FunctionHelper.stripDiacritics(newValue.text)
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final truncated =
        cleaned.length > maxLength ? cleaned.substring(0, maxLength) : cleaned;

    return TextEditingValue(
      text: truncated,
      selection: TextSelection.collapsed(offset: truncated.length),
    );
  }
}

typedef Functionhelper = FunctionHelper;
