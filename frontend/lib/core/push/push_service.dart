import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The phone's side of push messages.
abstract class PushService {
  /// False when this build has no push settings: nothing is asked and nothing is registered.
  bool get available;

  /// `ANDROID` or `IOS`.
  String get platform;

  /// This phone's address for push messages; null when the person said no or the phone cannot give one.
  /// [ask] shows the permission question when it has not been answered yet.
  Future<String?> token({bool ask = false});

  Stream<String> get tokenChanges;
}

class NoPushService implements PushService {
  const NoPushService();

  @override
  bool get available => false;

  @override
  String get platform => 'ANDROID';

  @override
  Future<String?> token({bool ask = false}) async => null;

  @override
  Stream<String> get tokenChanges => const Stream<String>.empty();
}

/// Firebase Cloud Messaging, configured at build time (see docs/ops/RELEASE_CHECKLIST.md), so no Firebase file is
/// kept in the repository.
class FirebasePushService implements PushService {
  const FirebasePushService(this._options);

  final FirebaseOptions _options;

  static const String _apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const String _projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String _senderId = String.fromEnvironment('FIREBASE_SENDER_ID');
  static const String _androidAppId = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
  static const String _iosAppId = String.fromEnvironment('FIREBASE_IOS_APP_ID');

  /// The settings of this build for this phone, or null.
  static FirebaseOptions? buildOptions() {
    if (kIsWeb) return null;
    final appId = switch (defaultTargetPlatform) {
      TargetPlatform.android => _androidAppId,
      TargetPlatform.iOS => _iosAppId,
      _ => '',
    };
    if (<String>[_apiKey, _projectId, _senderId, appId].any((v) => v.isEmpty)) return null;
    return FirebaseOptions(apiKey: _apiKey, appId: appId, messagingSenderId: _senderId, projectId: _projectId);
  }

  @override
  bool get available => true;

  @override
  String get platform => defaultTargetPlatform == TargetPlatform.iOS ? 'IOS' : 'ANDROID';

  Future<FirebaseMessaging> _messaging() async {
    if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: _options);
    return FirebaseMessaging.instance;
  }

  @override
  Future<String?> token({bool ask = false}) async {
    try {
      final messaging = await _messaging();
      final settings = ask ? await messaging.requestPermission() : await messaging.getNotificationSettings();
      final allowed = settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
      // The server sends to the FCM token; the newer registration id is a different kind of address.
      // ignore: deprecated_member_use
      return allowed ? await messaging.getToken() : null;
    } catch (_) {
      // No Google services, or no connection: the app works without push.
      return null;
    }
  }

  @override
  Stream<String> get tokenChanges async* {
    // ignore: deprecated_member_use
    yield* (await _messaging()).onTokenRefresh;
  }
}

final Provider<PushService> pushServiceProvider = Provider<PushService>((ref) {
  final options = FirebasePushService.buildOptions();
  return options == null ? const NoPushService() : FirebasePushService(options);
});
