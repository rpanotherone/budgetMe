import 'package:budgetme/core/network/api_response.dart';
import 'package:budgetme/core/security/token_store.dart';
import 'package:budgetme/features/auth/data/auth_models.dart';
import 'package:budgetme/features/auth/data/auth_repository.dart';
import 'package:budgetme/features/users/data/user_profile.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final AsyncNotifierProvider<AuthSessionController, UserProfile?>
    authSessionControllerProvider =
    AsyncNotifierProvider<AuthSessionController, UserProfile?>(
  AuthSessionController.new,
);

/// Holds the signed-in user. `AsyncLoading` only while the session is being
/// restored at startup; `AsyncData(null)` means signed out.
///
/// Sign-in/up/profile calls report failures by throwing to the caller and
/// leave this state untouched, so an error never leaks to other watchers.
class AuthSessionController extends AsyncNotifier<UserProfile?> {
  AuthRepository get _repository => ref.read(authRepositoryProvider);
  TokenStore get _tokens => ref.read(tokenStoreProvider);
  bool _restoring = false;

  @override
  Future<UserProfile?> build() async {
    _restoring = true;
    try {
      final access = await _tokens.readAccessToken();
      final refresh = await _tokens.readRefreshToken();
      if ((access == null || access.isEmpty) &&
          (refresh == null || refresh.isEmpty)) {
        return null;
      }
      // An expired/missing access token is handled by the auth interceptor
      // (refresh once, retry); if that fails it clears the tokens.
      return await _repository.currentUser();
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      // A first-attempt 401 means the interceptor's refresh either already
      // expired the session (tokens cleared) or failed transiently (network,
      // 5xx) - then keep the tokens. A 401 after a successful refresh and
      // retry (or a 403 after one) is a definitive rejection. A plain 403 means "authenticated but forbidden" and
      // never wipes the session: the backend answers 401 for missing/expired tokens.
      final retried = e.requestOptions.extra['auth_retried'] == true;
      if ((status == 401 || status == 403) && retried) {
        await _tokens.clear();
      }
      // On a network error tokens are kept so the next launch can restore.
      return null;
    } on ApiFormatException {
      return null;
    } catch (_) {
      return null;
    } finally {
      _restoring = false;
    }
  }

  Future<void> register({
    required String email,
    required String password,
    required String fullName,
    String? phone,
  }) async {
    final tokens = await _repository.register(
      email: email,
      password: password,
      fullName: fullName,
      phone: phone,
    );
    state = AsyncData<UserProfile?>(await _persistAndLoad(tokens));
  }

  Future<void> login({
    required String username,
    required String password,
  }) async {
    final tokens = await _repository.login(
      username: username,
      password: password,
    );
    state = AsyncData<UserProfile?>(await _persistAndLoad(tokens));
  }

  /// Returns false when the OTP verified but no account session is issued.
  Future<bool> loginWithOtp({
    required String destination,
    required String otp,
  }) async {
    final response = await _repository.verifyOtp(
      destination: destination,
      otp: otp,
    );
    final tokens = response.tokens;
    if (tokens == null) {
      return false;
    }
    state = AsyncData<UserProfile?>(await _persistAndLoad(tokens));
    return true;
  }

  /// Best-effort server logout; local tokens and session are always cleared.
  Future<void> logout() async {
    try {
      final refreshToken = await _tokens.readRefreshToken();
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await _repository.logout(refreshToken);
      }
    } catch (_) {
      // Ignore: the local session must end regardless.
    } finally {
      await _tokens.clear();
      state = const AsyncData<UserProfile?>(null);
    }
  }

  /// Called by the auth interceptor after a failed refresh.
  Future<void> handleSessionExpired() async {
    await _tokens.clear();
    if (!_restoring) {
      state = const AsyncData<UserProfile?>(null);
    }
  }

  Future<void> updateProfile({
    String? fullName,
    String? phone,
    String? preferredCurrency,
    String? locale,
  }) async {
    final user = await _repository.updateCurrentUser(
      fullName: fullName,
      phone: phone,
      preferredCurrency: preferredCurrency,
      locale: locale,
    );
    state = AsyncData<UserProfile?>(user);
  }

  Future<UserProfile> _persistAndLoad(AuthTokenResponse tokens) async {
    await _tokens.saveTokens(
      accessToken: tokens.accessToken,
      refreshToken: tokens.refreshToken,
      accessTokenExpiresAt: tokens.accessTokenExpiresAt,
    );
    try {
      final user = await _repository.currentUser();
      await _tokens.saveUserId(user.id);
      return user;
    } catch (_) {
      await _tokens.clear();
      rethrow;
    }
  }
}
