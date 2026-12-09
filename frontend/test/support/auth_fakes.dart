import 'dart:async';

import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:spenticals/features/auth/data/auth_models.dart';
import 'package:spenticals/features/auth/data/auth_repository.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeAuthRepository extends AuthRepository {
  FakeAuthRepository() : super(Dio());

  int registerCalls = 0;
  int loginCalls = 0;
  int otpCalls = 0;
  int forgotCalls = 0;

  /// When set, the next sendOtp throws it (and clears it).
  Object? otpError;

  /// When set, the next login throws it (and clears it).
  Object? loginError;

  /// When set, login waits for it (simulates a slow request).
  Completer<void>? loginGate;
  String? devOtp;
  String? devResetToken;

  @override
  Future<AuthTokenResponse> register({
    required String email,
    required String password,
    required String fullName,
    String? phone,
    String? verificationToken,
  }) async {
    registerCalls++;
    throw DioException(requestOptions: RequestOptions(path: '/register'));
  }

  @override
  Future<AuthTokenResponse> login({
    required String username,
    required String password,
  }) async {
    loginCalls++;
    await loginGate?.future;
    final err = loginError;
    if (err != null) {
      loginError = null;
      throw err;
    }
    throw DioException(requestOptions: RequestOptions(path: '/login'));
  }

  @override
  Future<OtpSendResponse> sendOtp(String destination) async {
    otpCalls++;
    final err = otpError;
    if (err != null) {
      otpError = null;
      throw err;
    }
    return OtpSendResponse(
      destination: destination,
      expiresInSeconds: 300,
      devOtp: devOtp,
    );
  }

  @override
  Future<String?> forgotPassword(String destination) async {
    forgotCalls++;
    return devResetToken;
  }

  Object? verifyResetError;

  /// The fake treats the typed code as the reset token, so tests can assert what reaches resetPassword.
  @override
  Future<String> verifyResetCode({
    required String destination,
    required String code,
  }) async {
    final err = verifyResetError;
    if (err != null) throw err;
    return code;
  }
}

class FakeSecureStorage implements FlutterSecureStorage {
  FakeSecureStorage([Map<String, String>? initial])
      : values = <String, String>{...?initial};

  final Map<String, String> values;

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      values[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      values.remove(key);
    } else {
      values[key] = value;
    }
  }

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    values.remove(key);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) async => null;
}

Future<void> pumpPage(
  WidgetTester tester,
  Widget page,
  FakeAuthRepository repo,
) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        secureStorageProvider.overrideWithValue(FakeSecureStorage()),
      ],
      child: MaterialApp(home: page),
    ),
  );
  await tester.pumpAndSettle();
}
