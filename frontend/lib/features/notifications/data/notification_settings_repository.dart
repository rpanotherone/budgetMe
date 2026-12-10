import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spenticals/core/network/api_endpoints.dart';
import 'package:spenticals/core/network/api_response.dart';
import 'package:spenticals/core/network/dio_provider.dart';

/// The server's notification switches of an account.
class NotificationSettings {
  const NotificationSettings({
    required this.pushEnabled,
    required this.emailEnabled,
    required this.pushAvailable,
    required this.emailAvailable,
  });

  factory NotificationSettings.fromJson(Map<String, dynamic> j) => NotificationSettings(
        pushEnabled: j['pushEnabled'] as bool? ?? false,
        emailEnabled: j['emailEnabled'] as bool? ?? false,
        pushAvailable: j['pushAvailable'] as bool? ?? false,
        emailAvailable: j['emailAvailable'] as bool? ?? false,
      );

  final bool pushEnabled;
  final bool emailEnabled;

  /// Whether the server can send on that channel to this account.
  final bool pushAvailable;
  final bool emailAvailable;
}

abstract class NotificationSettingsRepository {
  Future<NotificationSettings> get();

  Future<NotificationSettings> save({required bool push, required bool email});

  Future<void> registerDevice(String token, String platform);

  Future<void> removeDevice(String token);
}

class HttpNotificationSettingsRepository implements NotificationSettingsRepository {
  const HttpNotificationSettingsRepository(this._dio);

  final Dio _dio;

  @override
  Future<NotificationSettings> get() async {
    final r = await _dio.get<Object?>(ApiEndpoints.notificationSettings);
    return parseData(r.data, NotificationSettings.fromJson);
  }

  @override
  Future<NotificationSettings> save({required bool push, required bool email}) async {
    final r = await _dio.put<Object?>(ApiEndpoints.notificationSettings,
        data: <String, dynamic>{'pushEnabled': push, 'emailEnabled': email});
    return parseData(r.data, NotificationSettings.fromJson);
  }

  @override
  Future<void> registerDevice(String token, String platform) async => _dio
      .post<Object?>(ApiEndpoints.devices, data: <String, dynamic>{'token': token, 'platform': platform});

  @override
  Future<void> removeDevice(String token) async =>
      _dio.post<Object?>(ApiEndpoints.devicesRemove, data: <String, dynamic>{'token': token});
}

final Provider<NotificationSettingsRepository> notificationSettingsRepositoryProvider =
    Provider<NotificationSettingsRepository>((ref) => HttpNotificationSettingsRepository(ref.watch(dioProvider)));

final AutoDisposeFutureProvider<NotificationSettings> notificationSettingsProvider =
    FutureProvider.autoDispose<NotificationSettings>((ref) => ref.watch(notificationSettingsRepositoryProvider).get());
