import 'dart:math';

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

  /// Hôm nay chỉ hiện giờ, ngày khác hiện theo [otherDayPattern].
  static String? formatTimeOrDate(
    DateTime? dateTime, {
    String otherDayPattern = 'dd/MM/yyyy',
  }) {
    if (dateTime == null) return null;
    final local = dateTime.toLocal();
    final now = DateTime.now();
    final isToday =
        local.year == now.year &&
        local.month == now.month &&
        local.day == now.day;
    return formatDateTime(local, pattern: isToday ? 'HH:mm' : otherDayPattern);
  }

  static String formatCurrency(
    num? amount, {
    String suffix = 'đ',
    String placeholder = '-',
  }) {
    if (amount == null) return placeholder;
    return '${formatNumber(amount)} $suffix';
  }

  /// Format số với dấu phân cách hàng nghìn theo locale Việt Nam.
  /// Ví dụ: 1500000 -> "1.500.000".
  static String formatNumber(num? value, {String placeholder = ''}) {
    if (value == null) return placeholder;
    return NumberFormat.decimalPattern('vi').format(value);
  }

  /// Parse chuỗi đã format hàng nghìn về số nguyên.
  /// Ví dụ: "1.500.000" -> 1500000.
  static int? parseGroupedInt(String? text) {
    final digits = (text ?? '').replaceAll(RegExp(r'[^\d]'), '');
    if (digits.isEmpty) return null;
    return int.tryParse(digits);
  }

  /// Sinh UUID v4.
  static String generateUuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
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
    final truncated = cleaned.length > maxLength
        ? cleaned.substring(0, maxLength)
        : cleaned;

    return TextEditingValue(
      text: truncated,
      selection: TextSelection.collapsed(offset: truncated.length),
    );
  }
}

/// Formatter cho mã phòng: cho phép chữ hoa, số, gạch ngang và gạch dưới.
class RoomCodeFormatter extends TextInputFormatter {
  final int maxLength;

  const RoomCodeFormatter({this.maxLength = 20});

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final cleaned = FunctionHelper.stripDiacritics(newValue.text)
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9_-]'), '');
    final truncated = cleaned.length > maxLength
        ? cleaned.substring(0, maxLength)
        : cleaned;

    return TextEditingValue(
      text: truncated,
      selection: TextSelection.collapsed(offset: truncated.length),
    );
  }
}

/// Formatter tự động thêm dấu phân cách hàng nghìn khi nhập số nguyên.
/// Ví dụ: 1500000 -> "1.500.000".
class ThousandsSeparatorInputFormatter extends TextInputFormatter {
  const ThousandsSeparatorInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final raw = newValue.text;
    final digits = raw.replaceAll(RegExp(r'[^\d]'), '');

    if (digits.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }

    final value = int.tryParse(digits);
    if (value == null) return newValue;

    final formatted = FunctionHelper.formatNumber(value);
    final cursor = newValue.selection.baseOffset;
    final safeCursor = cursor < 0
        ? raw.length
        : cursor.clamp(0, raw.length).toInt();
    final digitsBeforeCursor = raw
        .substring(0, safeCursor)
        .replaceAll(RegExp(r'[^\d]'), '')
        .length;

    var newOffset = formatted.length;
    if (digitsBeforeCursor == 0) {
      newOffset = 0;
    } else {
      var seen = 0;
      for (var i = 0; i < formatted.length; i++) {
        if (RegExp(r'\d').hasMatch(formatted[i])) {
          seen++;
          if (seen == digitsBeforeCursor) {
            newOffset = i + 1;
            break;
          }
        }
      }
    }

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: newOffset),
    );
  }
}

typedef Functionhelper = FunctionHelper;
