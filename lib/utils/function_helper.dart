import 'package:intl/intl.dart';

class FunctionHelper {
  FunctionHelper._();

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

  /// Parse số thực, chấp nhận dấu phẩy thập phân kiểu Việt Nam ("150,5").
  static double? parseDecimal(String? value) {
    final text = value?.trim();
    if (text == null || text.isEmpty) return null;
    return double.tryParse(text.replaceAll(',', '.'));
  }
}

typedef Functionhelper = FunctionHelper;
