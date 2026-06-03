import 'package:budgetme/core/network/api_endpoints.dart';
import 'package:budgetme/core/network/dio_provider.dart';
import 'package:budgetme/features/auth/data/auth_models.dart';
import 'package:budgetme/features/users/data/user_profile.dart';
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
      },
    );
    return AuthTokenResponse.fromJson(_data(response));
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
    return AuthTokenResponse.fromJson(_data(response));
  }

  Future<OtpSendResponse> sendOtp(String destination) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.authOtpSend,
      data: <String, dynamic>{'destination': destination},
    );
    return OtpSendResponse.fromJson(_data(response));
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
    return OtpVerifyResponse.fromJson(_data(response));
  }

  Future<String?> forgotPassword(String destination) async {
    final response = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.authPasswordForgot,
      data: <String, dynamic>{'destination': destination},
    );
    return _data(response)['devResetToken'] as String?;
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
    return AuthTokenResponse.fromJson(_data(response));
  }

  Future<void> logout(String refreshToken) {
    return _dio.post<void>(
      ApiEndpoints.authLogout,
      data: <String, dynamic>{'refreshToken': refreshToken},
    );
  }

  Future<UserProfile> currentUser(String accessToken) async {
    final response = await _dio.get<Map<String, dynamic>>(
      ApiEndpoints.currentUser,
      options: Options(headers: <String, dynamic>{
        'Authorization': 'Bearer $accessToken',
      }),
    );
    return UserProfile.fromJson(_data(response));
  }

  Future<UserProfile> updateCurrentUser({
    required String accessToken,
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
      options: Options(headers: <String, dynamic>{
        'Authorization': 'Bearer $accessToken',
      }),
    );
    return UserProfile.fromJson(_data(response));
  }

  Map<String, dynamic> _data(Response<Map<String, dynamic>> response) {
    return response.data?['data'] as Map<String, dynamic>;
  }
}
