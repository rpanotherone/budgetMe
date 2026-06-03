import 'package:budgetme/core/security/secure_storage_provider.dart';
import 'package:budgetme/core/security/token_keys.dart';
import 'package:budgetme/features/auth/data/auth_models.dart';
import 'package:budgetme/features/auth/data/auth_repository.dart';
import 'package:budgetme/features/users/data/user_profile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final AsyncNotifierProvider<AuthSessionController, UserProfile?>
    authSessionControllerProvider =
    AsyncNotifierProvider<AuthSessionController, UserProfile?>(
  AuthSessionController.new,
);

class AuthSessionController extends AsyncNotifier<UserProfile?> {
  late final AuthRepository _repository;
  late final FlutterSecureStorage _storage;

  @override
  Future<UserProfile?> build() async {
    _repository = ref.watch(authRepositoryProvider);
    _storage = ref.watch(secureStorageProvider);
    final accessToken = await _storage.read(key: TokenKeys.accessToken);
    if (accessToken == null || accessToken.isEmpty) {
      return null;
    }
    return _repository.currentUser(accessToken);
  }

  Future<void> register({
    required String email,
    required String password,
    required String fullName,
    String? phone,
  }) async {
    state = const AsyncLoading<UserProfile?>();
    state = await AsyncValue.guard(() async {
      final tokens = await _repository.register(
        email: email,
        password: password,
        fullName: fullName,
        phone: phone,
      );
      return _persistAndLoad(tokens);
    });
  }

  Future<void> login({
    required String username,
    required String password,
  }) async {
    state = const AsyncLoading<UserProfile?>();
    state = await AsyncValue.guard(() async {
      final tokens = await _repository.login(
        username: username,
        password: password,
      );
      return _persistAndLoad(tokens);
    });
  }

  Future<void> refresh() async {
    final refreshToken = await _storage.read(key: TokenKeys.refreshToken);
    if (refreshToken == null || refreshToken.isEmpty) {
      return;
    }

    state = await AsyncValue.guard(() async {
      final tokens = await _repository.refreshToken(refreshToken);
      return _persistAndLoad(tokens);
    });
  }

  Future<bool> loginWithOtp({
    required String destination,
    required String otp,
  }) async {
    state = const AsyncLoading<UserProfile?>();
    final result = await AsyncValue.guard(() async {
      final response = await _repository.verifyOtp(
        destination: destination,
        otp: otp,
      );
      final tokens = response.tokens;
      if (tokens == null) {
        return null;
      }
      return _persistAndLoad(tokens);
    });
    state = result;
    return result.valueOrNull != null;
  }

  Future<void> logout() async {
    final refreshToken = await _storage.read(key: TokenKeys.refreshToken);
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _repository.logout(refreshToken);
    }
    await _storage.delete(key: TokenKeys.accessToken);
    await _storage.delete(key: TokenKeys.refreshToken);
    await _storage.delete(key: TokenKeys.tokenExpiry);
    await _storage.delete(key: TokenKeys.userId);
    state = const AsyncData<UserProfile?>(null);
  }

  Future<void> updateProfile({
    String? fullName,
    String? phone,
    String? preferredCurrency,
    String? locale,
  }) async {
    final accessToken = await _storage.read(key: TokenKeys.accessToken);
    if (accessToken == null || accessToken.isEmpty) {
      state = AsyncError<UserProfile?>(
        StateError('Login is required'),
        StackTrace.current,
      );
      return;
    }

    state = await AsyncValue.guard(() {
      return _repository.updateCurrentUser(
        accessToken: accessToken,
        fullName: fullName,
        phone: phone,
        preferredCurrency: preferredCurrency,
        locale: locale,
      );
    });
  }

  Future<UserProfile> _persistAndLoad(AuthTokenResponse tokens) async {
    await _storage.write(key: TokenKeys.accessToken, value: tokens.accessToken);
    await _storage.write(
      key: TokenKeys.refreshToken,
      value: tokens.refreshToken,
    );
    await _storage.write(
      key: TokenKeys.tokenExpiry,
      value: tokens.accessTokenExpiresAt.toIso8601String(),
    );

    final user = await _repository.currentUser(tokens.accessToken);
    await _storage.write(key: TokenKeys.userId, value: user.id);
    return user;
  }
}
