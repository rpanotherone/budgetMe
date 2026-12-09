import 'package:spenticals/core/local/local_providers.dart';
import 'package:spenticals/core/security/secure_storage_provider.dart';
import 'package:spenticals/core/security/token_keys.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The tokens of the signed-in account: per profile for an online profile, so profiles never share a session.
final Provider<TokenStore> tokenStoreProvider = Provider<TokenStore>(
  (Ref ref) => TokenStore(
    ref.watch(secureStorageProvider),
    prefix: profileTokenPrefix(ref.watch(
        activeOnlineSessionProvider.select((s) => s?.profileId))),
  ),
);

String profileTokenPrefix(String? profileId) =>
    profileId == null ? '' : 'profile.$profileId.';

/// Thin wrapper over secure storage for the session tokens.
class TokenStore {
  const TokenStore(this._storage, {this.prefix = ''});

  final FlutterSecureStorage _storage;
  final String prefix;

  Future<String?> readAccessToken() =>
      _storage.read(key: '$prefix${TokenKeys.accessToken}');

  Future<String?> readRefreshToken() =>
      _storage.read(key: '$prefix${TokenKeys.refreshToken}');

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
    required DateTime accessTokenExpiresAt,
  }) async {
    await _storage.write(key: '$prefix${TokenKeys.accessToken}', value: accessToken);
    await _storage.write(key: '$prefix${TokenKeys.refreshToken}', value: refreshToken);
    await _storage.write(
      key: '$prefix${TokenKeys.tokenExpiry}',
      value: accessTokenExpiresAt.toIso8601String(),
    );
  }

  Future<void> saveUserId(String id) =>
      _storage.write(key: '$prefix${TokenKeys.userId}', value: id);

  Future<void> clear() async {
    await _storage.delete(key: '$prefix${TokenKeys.accessToken}');
    await _storage.delete(key: '$prefix${TokenKeys.refreshToken}');
    await _storage.delete(key: '$prefix${TokenKeys.tokenExpiry}');
    await _storage.delete(key: '$prefix${TokenKeys.userId}');
  }
}
