part of 'auth_bloc.dart';

@immutable
sealed class AuthEvent {
  const AuthEvent();
}

/// Kiểm tra trạng thái phiên đăng nhập khi khởi động app
final class AuthCheckEvent extends AuthEvent {
  const AuthCheckEvent();
}

/// Yêu cầu đăng nhập
final class AuthLoginEvent extends AuthEvent {
  final LoginRequest request;

  const AuthLoginEvent(this.request);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthLoginEvent &&
          runtimeType == other.runtimeType &&
          request == other.request;

  @override
  int get hashCode => request.hashCode;
}

/// Yêu cầu đăng ký tài khoản mới
final class AuthRegisterEvent extends AuthEvent {
  final RegisterRequest request;

  const AuthRegisterEvent(this.request);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthRegisterEvent &&
          runtimeType == other.runtimeType &&
          request == other.request;

  @override
  int get hashCode => request.hashCode;
}

/// Yêu cầu đăng xuất tài khoản
final class AuthLogoutEvent extends AuthEvent {
  const AuthLogoutEvent();
}

/// Yêu cầu xác thực mã OTP
final class AuthVerifyOtpEvent extends AuthEvent {
  final String email;
  final String otp;

  const AuthVerifyOtpEvent({required this.email, required this.otp});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthVerifyOtpEvent &&
          runtimeType == other.runtimeType &&
          email == other.email &&
          otp == other.otp;

  @override
  int get hashCode => Object.hash(email, otp);
}

/// Yêu cầu gửi lại mã OTP
final class AuthResendOtpEvent extends AuthEvent {
  final String email;

  const AuthResendOtpEvent(this.email);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthResendOtpEvent &&
          runtimeType == other.runtimeType &&
          email == other.email;

  @override
  int get hashCode => email.hashCode;
}

/// Yêu cầu gửi mã OTP quên mật khẩu
final class AuthForgotPasswordEvent extends AuthEvent {
  final String email;

  const AuthForgotPasswordEvent(this.email);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthForgotPasswordEvent &&
          runtimeType == other.runtimeType &&
          email == other.email;

  @override
  int get hashCode => email.hashCode;
}

/// Xác thực mã OTP đặt lại mật khẩu để lấy resetToken
final class AuthVerifyResetOtpEvent extends AuthEvent {
  final String email;
  final String otp;

  const AuthVerifyResetOtpEvent({required this.email, required this.otp});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthVerifyResetOtpEvent &&
          runtimeType == other.runtimeType &&
          email == other.email &&
          otp == other.otp;

  @override
  int get hashCode => Object.hash(email, otp);
}

/// Đặt lại mật khẩu mới với resetToken
final class AuthResetPasswordEvent extends AuthEvent {
  final String resetToken;
  final String newPassword;

  const AuthResetPasswordEvent({
    required this.resetToken,
    required this.newPassword,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthResetPasswordEvent &&
          runtimeType == other.runtimeType &&
          resetToken == other.resetToken &&
          newPassword == other.newPassword;

  @override
  int get hashCode => Object.hash(resetToken, newPassword);
}

/// Cập nhật thông tin user trong state Authenticated sau khi chỉnh sửa hồ sơ
final class AuthProfileUpdatedEvent extends AuthEvent {
  final UserModel user;

  const AuthProfileUpdatedEvent(this.user);

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AuthProfileUpdatedEvent &&
          runtimeType == other.runtimeType &&
          user == other.user;

  @override
  int get hashCode => user.hashCode;
}
