class ApiEndpoints {
  const ApiEndpoints._();

  static const String authRegister = '/api/v1/auth/register';
  static const String authLogin = '/api/v1/auth/login';
  static const String authOtpSend = '/api/v1/auth/otp/send';
  static const String authOtpVerify = '/api/v1/auth/otp/verify';
  static const String authPasswordForgot = '/api/v1/auth/password/forgot';
  static const String authPasswordReset = '/api/v1/auth/password/reset';
  static const String authRefreshToken = '/api/v1/auth/refresh-token';
  static const String authLogout = '/api/v1/auth/logout';

  static const String currentUser = '/api/v1/users/me';
}
