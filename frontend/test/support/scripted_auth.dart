import 'dart:async';

import 'package:spenticals/app/spenticals_app.dart';
import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:spenticals/core/security/token_keys.dart';
import 'package:spenticals/features/auth/data/auth_models.dart';
import 'package:spenticals/features/auth/data/auth_repository.dart';
import 'package:spenticals/features/onboarding/data/onboarding_storage.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'auth_fakes.dart';

/// A tiny in-memory "backend" behind the real [AuthRepository] interface, used by the login/logout test-suite.
/// It mimics the real API contract: generic 401 for any bad credential, 400 for blank fields, email is trimmed and
/// case-insensitive, refresh tokens are per login and revoked by logout.
class ScriptedAuth extends AuthRepository {
  ScriptedAuth(this.storage) : super(Dio());

  final FakeSecureStorage storage;

  /// email(lowercase) -> password
  final Map<String, String> passwords = <String, String>{};
  final Map<String, UserProfile> profiles = <String, UserProfile>{};
  final Map<String, String> phones = <String, String>{};

  /// access token -> email, refresh token -> email (server-side session table)
  final Map<String, String> accessOwners = <String, String>{};
  final Map<String, String> refreshOwners = <String, String>{};

  bool offline = false;
  Object? logoutError;
  Completer<void>? loginGate;
  String? otpToIssue;
  bool otpHasAccount = true;
  int _n = 0;

  final List<String> loginUsernames = <String>[];
  final List<String> loginPasswords = <String>[];
  final List<String> logoutTokens = <String>[];
  int currentUserCalls = 0;
  int loginCalls = 0;
  int registerCalls = 0;

  void addUser(String email, String password,
      {String? name, String? phone, String? id}) {
    final key = email.toLowerCase();
    passwords[key] = password;
    profiles[key] = UserProfile(
      id: id ?? 'id-$key',
      email: key,
      fullName: name ?? 'User ${key.split('@').first}',
      phone: phone,
    );
    if (phone != null) {
      phones[phone] = key;
    }
  }

  static DioException error(int status, String message, {String path = '/x'}) =>
      DioException(
        requestOptions: RequestOptions(path: path),
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: RequestOptions(path: path),
          statusCode: status,
          data: <String, dynamic>{
            'success': false,
            'message': message,
            'data': null,
          },
        ),
      );

  DioException get _down => DioException.connectionError(
        requestOptions: RequestOptions(path: '/x'),
        reason: 'offline',
      );

  AuthTokenResponse _issue(String email) {
    final n = ++_n;
    final access = 'access-$n';
    final refresh = 'refresh-$n';
    accessOwners[access] = email;
    refreshOwners[refresh] = email;
    return AuthTokenResponse(
      accessToken: access,
      refreshToken: refresh,
      tokenType: 'Bearer',
      accessTokenExpiresAt: DateTime.utc(2030),
    );
  }

  String? _resolve(String username) {
    final u = username.trim();
    if (u.contains('@')) {
      return u.toLowerCase();
    }
    return phones[u.replaceAll(' ', '')];
  }

  @override
  Future<AuthTokenResponse> register({
    required String email,
    required String password,
    required String fullName,
    String? phone,
    String? verificationToken,
  }) async {
    registerCalls++;
    throw error(409, 'A user with this email already exists');
  }

  @override
  Future<AuthTokenResponse> login({
    required String username,
    required String password,
  }) async {
    loginCalls++;
    loginUsernames.add(username);
    loginPasswords.add(password);
    final gate = loginGate;
    if (gate != null) {
      await gate.future;
    }
    if (offline) {
      throw _down;
    }
    if (username.trim().isEmpty) {
      throw error(400, 'username must not be blank');
    }
    if (password.trim().isEmpty) {
      throw error(400, 'password must not be blank');
    }
    final email = _resolve(username);
    if (email == null || passwords[email] != password) {
      throw error(401, 'Invalid username or password');
    }
    return _issue(email);
  }

  @override
  Future<OtpSendResponse> sendOtp(String destination) async {
    if (offline) {
      throw _down;
    }
    return OtpSendResponse(
      destination: destination,
      expiresInSeconds: 600,
      devOtp: otpToIssue,
    );
  }

  @override
  Future<OtpVerifyResponse> verifyOtp({
    required String destination,
    required String otp,
  }) async {
    if (offline) {
      throw _down;
    }
    if (otp != otpToIssue) {
      throw error(400, 'OTP is invalid or expired');
    }
    final email = _resolve(destination);
    return OtpVerifyResponse(
      verified: true,
      verificationToken: 'vt',
      tokens: otpHasAccount && email != null && passwords.containsKey(email)
          ? _issue(email)
          : null,
    );
  }

  @override
  Future<UserProfile> currentUser() async {
    currentUserCalls++;
    if (offline) {
      throw _down;
    }
    final access = storage.values[TokenKeys.accessToken];
    final email = accessOwners[access];
    if (email == null) {
      throw error(401, 'Authentication required');
    }
    return profiles[email]!;
  }

  @override
  Future<void> logout(String refreshToken) async {
    logoutTokens.add(refreshToken);
    if (offline) {
      throw _down;
    }
    final e = logoutError;
    if (e != null) {
      throw e;
    }
    refreshOwners.remove(refreshToken);
  }
}

class SeenOnboarding implements OnboardingStorage {
  SeenOnboarding([this.seen = true]);
  bool seen;

  @override
  Future<bool> hasSeenOnboarding() async => seen;

  @override
  Future<void> markSeen() async => seen = true;
}

/// Pumps the REAL [SpenticalsApp] (router, guards, session controller) on top of [ScriptedAuth].
Future<ProviderContainer> pumpScriptedApp(
  WidgetTester tester,
  ScriptedAuth repo,
  FakeSecureStorage storage, {
  bool seen = true,
}) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ProviderScope(
    overrides: [
      authRepositoryProvider.overrideWithValue(repo),
      secureStorageProvider.overrideWithValue(storage),
      onboardingStorageProvider.overrideWithValue(SeenOnboarding(seen)),
    ],
    child: const SpenticalsApp(),
  ));
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
}

/// Home/Profile render with the test font and overflow; drain those layout exceptions (they are not under test).
void drainLayoutExceptions(WidgetTester tester) {
  while (tester.takeException() != null) {}
}

/// Enters email/password into the login form (fields are the first two TextFields in login mode).
Future<void> fillLogin(
    WidgetTester tester, String user, String password) async {
  await tester.enterText(find.byType(TextField).at(0), user);
  await tester.enterText(find.byType(TextField).at(1), password);
}
