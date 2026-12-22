import 'package:flutter/widgets.dart';
import 'package:roomee/core/localization/app_localizations.dart';
import 'package:roomee/utils/function_helper.dart';

class ValidationConfig {
  ValidationConfig._();

  static final RegExp email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');
  static final RegExp vnPhone = RegExp(r'^(?:\+84|0)(?:3|5|7|8|9)\d{8}$');
  static final RegExp workspaceCode = RegExp(r'^[A-Z0-9]+$');
  static final RegExp roomCode = RegExp(r'^[A-Z0-9_-]+$');

  static const int emailMax = 255;
  static const int passwordMin = 8;
  static const int passwordMax = 255;
  static const int fullNameMax = 100;
  static const int bioMax = 500;
  static const int otpLength = 6;
  static const int workspaceCodeMax = 6;
  static const int roomCodeMax = 20;
  static const int roleNameMax = 100;
  static const int serviceFeeNameMax = 100;
  static const int serviceFeeUnitMax = 20;
  static const int serviceFeeNoteMax = 500;
  static const int serviceFeePriceMax = 1000000000;
  static const int amenityCustomNameMax = 100;
  static const int amenityCustomMax = 10;
  static const int listingTitleMax = 150;
  static const int listingDescriptionMax = 2000;
  static const int listingPriceMax = 1000000000;
  static const int listingMinLeaseMonthsMax = 60;
  static const int chatMessageMax = 2000;
}

/// Tầng 1 — rule nguyên tử, mỗi rule chỉ kiểm tra MỘT điều.
///
/// Quy ước (giống `.optional()` của zod): mọi rule, trừ `required`,
/// đều bỏ qua giá trị rỗng. Field bắt buộc thì ghép thêm `required()`.
/// Message được dịch lúc validate, nên đổi ngôn ngữ vẫn hiển thị đúng.
class Validators {
  Validators._();

  static bool _isEmpty(String? v) => v == null || v.trim().isEmpty;

  /// Chạy lần lượt các rule, trả về lỗi đầu tiên gặp phải.
  static FormFieldValidator<T> compose<T>(List<FormFieldValidator<T>> rules) {
    return (value) {
      for (final rule in rules) {
        final error = rule(value);
        if (error != null) return error;
      }
      return null;
    };
  }

  static FormFieldValidator<String> required({String? messageKey}) =>
      (v) =>
          _isEmpty(v) ? t(messageKey ?? 'validateErrors.fieldRequired') : null;

  /// Dùng cho field không phải String (segmented select, date object...).
  static FormFieldValidator<T> requiredValue<T>({String? messageKey}) =>
      (v) => v == null ? t(messageKey ?? 'validateErrors.fieldRequired') : null;

  static FormFieldValidator<String> minLength(
    int min, {
    bool trim = true,
    String? messageKey,
  }) => (v) {
    if (_isEmpty(v)) return null;
    final s = trim ? v!.trim() : v!;
    return s.length < min
        ? t(messageKey ?? 'validateErrors.minLength', {'min': '$min'})
        : null;
  };

  static FormFieldValidator<String> maxLength(
    int max, {
    bool trim = true,
    String? messageKey,
  }) => (v) {
    if (_isEmpty(v)) return null;
    final s = trim ? v!.trim() : v!;
    return s.length > max
        ? t(messageKey ?? 'validateErrors.maxLength', {'max': '$max'})
        : null;
  };

  static FormFieldValidator<String> pattern(RegExp regex, String messageKey) =>
      (v) {
        if (_isEmpty(v)) return null;
        return regex.hasMatch(v!.trim()) ? null : t(messageKey);
      };

  static FormFieldValidator<String> email() =>
      pattern(ValidationConfig.email, 'validateErrors.invalidEmail');

  static FormFieldValidator<String> vnPhone() =>
      pattern(ValidationConfig.vnPhone, 'validateErrors.invalidPhone');

  static FormFieldValidator<String> digits(int length, {String? messageKey}) =>
      pattern(
        RegExp('^\\d{$length}\$'),
        messageKey ?? 'validateErrors.invalidDigits',
      );

  /// So khớp với giá trị của field khác (đọc lazy qua callback).
  static FormFieldValidator<String> matches(
    String Function() other, {
    String messageKey = 'validateErrors.passwordsDoNotMatch',
  }) =>
      (v) => v == other() ? null : t(messageKey);
}

/// Tầng 2 — rule theo từng loại field, tương đương `ruleValidates.emailRule`,
/// `passwordRule`... bên BE. Screen chỉ gọi tầng này.
class FieldRules {
  FieldRules._();

  static FormFieldValidator<String> email({bool required = true}) =>
      Validators.compose([
        if (required) Validators.required(),
        Validators.maxLength(ValidationConfig.emailMax),
        Validators.email(),
      ]);

  /// Mật khẩu khi tạo mới / đổi mật khẩu.
  static FormFieldValidator<String> password() => Validators.compose([
    Validators.required(),
    Validators.minLength(
      ValidationConfig.passwordMin,
      trim: false,
      messageKey: 'validateErrors.passwordTooShort',
    ),
    Validators.maxLength(ValidationConfig.passwordMax, trim: false),
  ]);

  /// Mật khẩu khi đăng nhập: chỉ bắt buộc nhập (giống loginSchema min: 1).
  static FormFieldValidator<String> loginPassword() => Validators.required();

  static FormFieldValidator<String> confirmPassword(
    String Function() password,
  ) =>
      Validators.compose([Validators.required(), Validators.matches(password)]);

  static FormFieldValidator<String> phone({bool required = false}) =>
      Validators.compose([
        if (required) Validators.required(),
        Validators.vnPhone(),
      ]);

  static FormFieldValidator<String> fullName({bool required = true}) =>
      Validators.compose([
        if (required) Validators.required(),
        Validators.maxLength(ValidationConfig.fullNameMax),
      ]);

  static FormFieldValidator<String> bio() =>
      Validators.maxLength(ValidationConfig.bioMax);

  static FormFieldValidator<String> otp() => Validators.compose([
    Validators.required(messageKey: 'validateErrors.otpInvalid'),
    Validators.digits(
      ValidationConfig.otpLength,
      messageKey: 'validateErrors.otpInvalid',
    ),
  ]);

  static FormFieldValidator<String> workspaceCode({bool required = true}) =>
      Validators.compose([
        if (required) Validators.required(),
        Validators.maxLength(ValidationConfig.workspaceCodeMax),
        Validators.pattern(
          ValidationConfig.workspaceCode,
          'validateErrors.invalidWorkspaceCode',
        ),
      ]);

  static FormFieldValidator<String> roomCode({bool required = true}) =>
      Validators.compose([
        if (required) Validators.required(),
        Validators.maxLength(ValidationConfig.roomCodeMax),
        Validators.pattern(
          ValidationConfig.roomCode,
          'validateErrors.invalidRoomCode',
        ),
      ]);

  static FormFieldValidator<String> roleName() => Validators.compose([
    Validators.required(),
    Validators.maxLength(ValidationConfig.roleNameMax),
  ]);

  /// Tên phí dịch vụ: bắt buộc, ≤ 100 ký tự (khớp `serviceFee.nameInvalid` của BE).
  static FormFieldValidator<String> serviceFeeName() => Validators.compose([
    Validators.required(),
    Validators.maxLength(ValidationConfig.serviceFeeNameMax),
  ]);

  /// Đơn vị: bắt buộc với `by_meter` / `by_quantity`, ≤ 20 ký tự.
  static FormFieldValidator<String> serviceFeeUnit({bool required = false}) =>
      Validators.compose([
        if (required)
          Validators.required(messageKey: 'validateErrors.unitRequired'),
        Validators.maxLength(
          ValidationConfig.serviceFeeUnitMax,
          messageKey: 'validateErrors.unitRequired',
        ),
      ]);

  /// Đơn giá nhập dạng đã format hàng nghìn (`1.500.000`): bắt buộc + trong khoảng 0..1e9.
  static FormFieldValidator<String> serviceFeePrice() => (value) {
    if (value == null || value.trim().isEmpty) {
      return t('validateErrors.priceRequired');
    }
    final price = FunctionHelper.parseGroupedInt(value);
    if (price == null ||
        price < 0 ||
        price > ValidationConfig.serviceFeePriceMax) {
      return t('validateErrors.priceOutOfRange');
    }
    return null;
  };

  static FormFieldValidator<String> listingTitle({bool required = false}) =>
      Validators.compose([
        if (required) Validators.required(),
        Validators.maxLength(ValidationConfig.listingTitleMax),
      ]);

  static FormFieldValidator<String> listingDescription({
    bool required = false,
  }) => Validators.compose([
    if (required) Validators.required(),
    Validators.maxLength(ValidationConfig.listingDescriptionMax),
  ]);

  /// Giá thuê / tiền cọc của tin, nhập dạng đã format hàng nghìn. Để trống = 0.
  static FormFieldValidator<String> listingPrice({
    bool required = false,
  }) => (value) {
    final price = FunctionHelper.parseGroupedInt(value) ?? 0;
    if (required && price <= 0) {
      return t('validateErrors.listingPriceRequired');
    }
    return price > ValidationConfig.listingPriceMax
        ? t('validateErrors.amountOutOfRange')
        : null;
  };

  static FormFieldValidator<String> listingMinLeaseMonths() => (value) {
    if (value == null || value.trim().isEmpty) return null;
    final months = int.tryParse(value.trim());
    return months == null ||
            months < 1 ||
            months > ValidationConfig.listingMinLeaseMonthsMax
        ? t('validateErrors.minLeaseOutOfRange', {
            'max': '${ValidationConfig.listingMinLeaseMonthsMax}',
          })
        : null;
  };
}
