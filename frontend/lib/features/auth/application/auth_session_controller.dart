import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/core/security/token_store.dart';
import 'package:spenticals/features/auth/data/auth_models.dart';
import 'package:spenticals/features/auth/data/auth_repository.dart';
import 'package:spenticals/features/users/data/user_profile.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// True when session restore failed because the server could not be reached (or answered transiently) while tokens
/// are still stored: the user looks signed out but the session is kept. Cleared on a successful restore or sign-in.
final StateProvider<bool> sessionKeptOfflineProvider =
    StateProvider<bool>((ref) => false);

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
    if (ref.watch(profileAppProvider)) {
      // The account of an online profile was loaded when it was unlocked.
      final online = ref.watch(activeOnlineSessionProvider);
      if (online != null) return online.user;
      // Local-first: "signed in" means an unlocked local profile; there is no server session to restore.
      final local = ref.watch(activeLocalSessionProvider);
      if (local == null) return null;
      return UserProfile(
        id: local.identity.userId,
        email: 'On this device',
        fullName: local.identity.userName,
      );
    }
    _restoring = true;
    try {
      return await _restore();
    } finally {
      _restoring = false;
    }
  }

  /// Re-runs session restore without going through `AsyncLoading` (so the UI stays where it is). Returns true when
  /// the session was restored; on failure the tokens are kept (unless the server definitively rejected them) and the
  /// "offline" flag tells the login screen to explain what happened.
  Future<bool> retryRestore() async {
    final user = await _restore();
    if (user != null) {
      state = AsyncData<UserProfile?>(user);
      return true;
    }
    return false;
  }

  Future<UserProfile?> _restore() async {
    final offline = ref.read(sessionKeptOfflineProvider.notifier);
    try {
      final access = await _tokens.readAccessToken();
      final refresh = await _tokens.readRefreshToken();
      if ((access == null || access.isEmpty) &&
          (refresh == null || refresh.isEmpty)) {
        _setOffline(offline, false);
        return null;
      }
      // An expired/missing access token is handled by the auth interceptor
      // (refresh once, retry); if that fails it clears the tokens.
      final user = await _repository.currentUser();
      _setOffline(offline, false);
      return user;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      // A first-attempt 401 means the interceptor's refresh either already
      // expired the session (tokens cleared) or failed transiently (network,
      // 5xx) - then keep the tokens. A 401 after a successful refresh and
      // retry (or a 403 after one) is a definitive rejection. A plain 403 means
      // "authenticated but forbidden" and never wipes the session: the backend
      // answers 401 for missing/expired tokens.
      final retried = e.requestOptions.extra['auth_retried'] == true;
      if ((status == 401 || status == 403) && retried) {
        await _tokens.clear();
      }
      // On a network error tokens are kept so the next launch can restore;
      // tell the login screen so it can explain why the user looks signed out.
      final refresh = await _tokens.readRefreshToken();
      _setOffline(offline, refresh != null && refresh.isNotEmpty);
      return null;
    } on ApiFormatException {
      return null;
    } catch (_) {
      return null;
    }
  }

  // Deferred: this can run while a provider is being built, and providers must not be modified synchronously then.
  void _setOffline(StateController<bool> flag, bool value) {
    Future<void>.microtask(() {
      if (flag.state != value) {
        flag.state = value;
      }
    });
  }

  Future<void> register({
    required String email,
    required String password,
    required String fullName,
    String? phone,
    String? verificationToken,
  }) async {
    final tokens = await _repository.register(
      email: email,
      password: password,
      fullName: fullName,
      phone: phone,
      verificationToken: verificationToken,
    );
    state = AsyncData<UserProfile?>(await _persistAndLoad(tokens));
  }

  /// Emails a confirmation code. Returns the code only from development servers.
  Future<String?> sendEmailCode(String email) async => (await _repository.sendOtp(email)).devOtp;

  /// The proof to register [email] with; null when the address already has an account, which is now signed in.
  Future<String?> confirmEmail({required String email, required String code}) async {
    final response = await _repository.verifyOtp(destination: email, otp: code);
    final tokens = response.tokens;
    if (tokens == null) {
      return response.verificationToken;
    }
    state = AsyncData<UserProfile?>(await _persistAndLoad(tokens));
    return null;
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
    if (ref.read(profileAppProvider)) {
      // Signing out locks the profile. An online profile stays signed in to its account on this phone; the PIN
      // guards it, and "delete" or "remove from this phone" ends the server session.
      // Both handles first: ending one session rebuilds this controller, after which `ref` cannot be used.
      final online = ref.read(activeOnlineSessionProvider.notifier);
      final local = ref.read(activeLocalSessionProvider.notifier);
      online.deactivate();
      await local.deactivate();
      return;
    }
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
    if (ref.read(profileAppProvider)) {
      // Back to the picker; unlocking the profile again asks for a new email code.
      ref.read(activeOnlineSessionProvider.notifier).deactivate();
      return;
    }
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
    final online = ref.read(activeOnlineSessionProvider);
    if (online != null) {
      ref.read(activeOnlineSessionProvider.notifier)
          .activate(OnlineSession(profileId: online.profileId, user: user));
    }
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
      ref.read(sessionKeptOfflineProvider.notifier).state = false;
      return user;
    } catch (_) {
      await _tokens.clear();
      rethrow;
    }
  }
}
