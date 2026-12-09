import 'package:spenticals/core/online/profile_export.dart' show receiptsKey;
import 'package:spenticals/core/config/config_provider.dart';
import 'package:spenticals/core/network/api_endpoints.dart';
import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/core/network/dio_provider.dart';
import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:spenticals/core/security/token_store.dart';
import 'package:spenticals/features/auth/data/auth_models.dart';
import 'package:spenticals/features/auth/data/auth_repository.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The profile has no usable server session: the person must prove their email again.
class SignInRequiredException implements Exception {
  const SignInRequiredException();
}

/// What a correct email code leads to: signed in (the account exists) or a proof used to create it.
class CodeResult {
  const CodeResult({this.user, this.verificationToken});

  final UserProfile? user;
  final String? verificationToken;
}

/// The server account of one profile. Tokens are stored under that profile, so calls here never touch another
/// profile's session and work before the profile is unlocked.
abstract class OnlineGateway {
  /// Emails a code. Returns the code only from development servers.
  Future<String?> sendCode(String email);

  Future<CodeResult> verifyCode(String email, String code);

  Future<UserProfile> register({
    required String email,
    required String password,
    required String fullName,
    required String verificationToken,
  });

  /// Throws [SignInRequiredException] when the session is gone; network errors come through as [DioException].
  Future<UserProfile> currentUser();

  /// Sends an offline profile's data to the account. Safe to repeat.
  Future<void> upload(Map<String, Object?> data);

  Future<void> deleteAccount(String password);

  /// Best effort on the server; the tokens on this phone are always removed.
  Future<void> signOut();
}

class HttpOnlineGateway implements OnlineGateway {
  HttpOnlineGateway(this._dio, this._tokens) : _auth = AuthRepository(_dio);

  final Dio _dio;
  final TokenStore _tokens;
  final AuthRepository _auth;

  @override
  Future<String?> sendCode(String email) async => (await _auth.sendOtp(email)).devOtp;

  @override
  Future<CodeResult> verifyCode(String email, String code) async {
    final r = await _auth.verifyOtp(destination: email, otp: code);
    final tokens = r.tokens;
    if (tokens == null) return CodeResult(verificationToken: r.verificationToken);
    return CodeResult(user: await _signIn(tokens));
  }

  @override
  Future<UserProfile> register({
    required String email,
    required String password,
    required String fullName,
    required String verificationToken,
  }) async =>
      _signIn(await _auth.register(
        email: email,
        password: password,
        fullName: fullName,
        verificationToken: verificationToken,
      ));

  Future<UserProfile> _signIn(AuthTokenResponse tokens) async {
    await _tokens.saveTokens(
      accessToken: tokens.accessToken,
      refreshToken: tokens.refreshToken,
      accessTokenExpiresAt: tokens.accessTokenExpiresAt,
    );
    return _auth.currentUser();
  }

  @override
  Future<UserProfile> currentUser() async {
    final refresh = await _tokens.readRefreshToken();
    if (refresh == null || refresh.isEmpty) throw const SignInRequiredException();
    try {
      return await _auth.currentUser();
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      // The interceptor removes the tokens when the server rejects them.
      final left = await _tokens.readRefreshToken();
      if (left == null || left.isEmpty || (status == 401 && e.requestOptions.extra['auth_retried'] == true)) {
        throw const SignInRequiredException();
      }
      rethrow;
    }
  }

  @override
  Future<void> upload(Map<String, Object?> data) async {
    final r = await _dio.post<Map<String, dynamic>>(
      ApiEndpoints.profileImport,
      data: <String, Object?>{...data}..remove(receiptsKey),
      options: Options(
        sendTimeout: const Duration(minutes: 2),
        receiveTimeout: const Duration(minutes: 2),
      ),
    );
    unwrapData(r.data);
    // Photos follow one by one. A failure stops the upgrade; running it again is safe.
    for (final item in (data[receiptsKey] as List<Object?>? ?? const <Object?>[])) {
      final receipt = item! as Map<String, Object?>;
      final bytes = receipt['bytes']! as List<int>;
      await _dio.put<Object?>(
        '${ApiEndpoints.profileImport}/receipts/${receipt['transactionId']}',
        data: Stream<List<int>>.value(bytes),
        options: Options(
          contentType: receipt['contentType']! as String,
          headers: <String, Object>{Headers.contentLengthHeader: bytes.length},
          sendTimeout: const Duration(minutes: 2),
        ),
      );
    }
  }

  @override
  Future<void> deleteAccount(String password) async {
    await _dio.post<void>(ApiEndpoints.deleteAccount, data: <String, dynamic>{'password': password});
    await _tokens.clear();
  }

  @override
  Future<void> signOut() async {
    try {
      final refresh = await _tokens.readRefreshToken();
      if (refresh != null && refresh.isNotEmpty) await _auth.logout(refresh);
    } catch (_) {
      // Offline or already expired: removing the tokens below is what matters on this phone.
    } finally {
      await _tokens.clear();
    }
  }
}

/// The gateway of a profile id. Tests override it with a fake.
final Provider<OnlineGateway Function(String profileId)> onlineGatewayProvider =
    Provider<OnlineGateway Function(String profileId)>((ref) {
  final config = ref.watch(appConfigProvider);
  final storage = ref.watch(secureStorageProvider);
  return (String profileId) {
    final tokens = TokenStore(storage, prefix: profileTokenPrefix(profileId));
    return HttpOnlineGateway(
      buildApiClient(config, tokens, onSessionExpired: () async {}),
      tokens,
    );
  };
});
