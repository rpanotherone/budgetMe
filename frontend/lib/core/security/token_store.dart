import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:spenticals/core/security/token_keys.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final Provider<TokenStore> tokenStoreProvider = Provider<TokenStore>(
  (Ref ref) => TokenStore(ref.watch(secureStorageProvider)),
);

/// Thin wrapper over secure storage for the session tokens.
class TokenStore {
  const TokenStore(this._storage);

  final FlutterSecureStorage _storage;

  Future<String?> readAccessToken() =>
      _storage.read(key: TokenKeys.accessToken);

  Future<String?> readRefreshToken() =>
      _storage.read(key: TokenKeys.refreshToken);

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
    required DateTime accessTokenExpiresAt,
  }) async {
    await _storage.write(key: TokenKeys.accessToken, value: accessToken);
    await _storage.write(key: TokenKeys.refreshToken, value: refreshToken);
    await _storage.write(
      key: TokenKeys.tokenExpiry,
      value: accessTokenExpiresAt.toIso8601String(),
    );
  }

  Future<void> saveUserId(String id) =>
      _storage.write(key: TokenKeys.userId, value: id);

  Future<void> clear() async {
    await _storage.delete(key: TokenKeys.accessToken);
    await _storage.delete(key: TokenKeys.refreshToken);
    await _storage.delete(key: TokenKeys.tokenExpiry);
    await _storage.delete(key: TokenKeys.userId);
  }
}
