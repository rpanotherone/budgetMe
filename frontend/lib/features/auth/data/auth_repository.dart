import 'package:spenticals/core/network/api_endpoints.dart';
import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/core/network/dio_provider.dart';
import 'package:spenticals/features/auth/data/auth_models.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final Provider<AuthRepository> authRepositoryProvider =
    Provider<AuthRepository>(
  (Ref ref) => AuthRepository(ref.watch(dioProvider)),
);

class AuthRepository {
  const AuthRepository(this._dio);

  final Dio _dio;

  Future<AuthTokenResponse> register({
    required String email,
    required String password,
    required String fullName,
    String? phone,
    String? verificationToken,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.authRegister,
      data: <String, dynamic>{
        'email': email,
        'password': password,
        'fullName': fullName,
        'phone': phone,
        'preferredCurrency': 'INR',
        'locale': 'en-IN',
        if (verificationToken != null) 'verificationToken': verificationToken,
      },
    );
    return parseData(response.data, AuthTokenResponse.fromJson);
  }

  Future<AuthTokenResponse> login({
    required String username,
    required String password,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.authLogin,
      data: <String, dynamic>{
        'username': username,
        'password': password,
      },
    );
    return parseData(response.data, AuthTokenResponse.fromJson);
  }

  Future<OtpSendResponse> sendOtp(String destination) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.authOtpSend,
      data: <String, dynamic>{'destination': destination},
    );
    return parseData(response.data, OtpSendResponse.fromJson);
  }

  Future<OtpVerifyResponse> verifyOtp({
    required String destination,
    required String otp,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.authOtpVerify,
      data: <String, dynamic>{
        'destination': destination,
        'otp': otp,
      },
    );
    return parseData(response.data, OtpVerifyResponse.fromJson);
  }

  Future<String?> forgotPassword(String destination) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.authPasswordForgot,
      data: <String, dynamic>{'destination': destination},
    );
    // Production: null (the code is emailed). Dev servers (expose-dev-codes) return the code to prefill.
    return parseData(response.data,
        (Map<String, dynamic> j) => j['devOtp'] as String?);
  }

  /// Verifies the emailed reset code; returns the single-use reset token for [resetPassword].
  Future<String> verifyResetCode({
    required String destination,
    required String code,
  }) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.authPasswordForgotVerify,
      data: <String, dynamic>{'destination': destination, 'otp': code},
    );
    return parseData(
        response.data, (Map<String, dynamic> j) => j['resetToken'] as String);
  }

  Future<void> resetPassword({
    required String resetToken,
    required String newPassword,
  }) {
    return _dio.post<void>(
      ApiEndpoints.authPasswordReset,
      data: <String, dynamic>{
        'resetToken': resetToken,
        'newPassword': newPassword,
      },
    );
  }

  Future<AuthTokenResponse> refreshToken(String refreshToken) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.authRefreshToken,
      data: <String, dynamic>{'refreshToken': refreshToken},
    );
    return parseData(response.data, AuthTokenResponse.fromJson);
  }

  Future<void> logout(String refreshToken) {
    return _dio.post<void>(
      ApiEndpoints.authLogout,
      data: <String, dynamic>{'refreshToken': refreshToken},
    );
  }

  Future<UserProfile> currentUser() async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.currentUser,
    );
    return parseData(response.data, UserProfile.fromJson);
  }

  Future<UserProfile> updateCurrentUser({
    String? fullName,
    String? phone,
    String? preferredCurrency,
    String? locale,
  }) async {
    final response = await _dio.put<Map<String, dynamic>>(
      ApiEndpoints.currentUser,
      data: <String, dynamic>{
        'fullName': fullName,
        'phone': phone,
        'preferredCurrency': preferredCurrency,
        'locale': locale,
      },
    );
    return parseData(response.data, UserProfile.fromJson);
  }
}
