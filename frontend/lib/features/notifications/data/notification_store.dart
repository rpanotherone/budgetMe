import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// What the person has already seen, and a short log of "recurring items were added", kept on this phone per profile.
/// (Budget alerts themselves are not stored: they are worked out from the current budget, so the number on the Budget
/// screen and the alert can never disagree.)
class LoggedEvent {
  const LoggedEvent({required this.id, required this.title, required this.body, required this.atMs});

  final String id;
  final String title;
  final String body;
  final int atMs;

  Map<String, Object?> toJson() => <String, Object?>{'id': id, 'title': title, 'body': body, 'at': atMs};

  static LoggedEvent fromJson(Map<String, dynamic> j) => LoggedEvent(
      id: j['id'] as String, title: j['title'] as String, body: j['body'] as String, atMs: (j['at'] as num).toInt());
}

abstract class NotificationStore {
  Future<Set<String>> readIds(String scope);
  Future<void> markRead(String scope, Iterable<String> ids);
  Future<List<LoggedEvent>> events(String scope);
  Future<void> addEvent(String scope, LoggedEvent event);
}

const int _maxEvents = 30;
const int _maxReadIds = 400;

class SharedPreferencesNotificationStore implements NotificationStore {
  const SharedPreferencesNotificationStore();

  String _read(String s) => 'notif.read.$s';
  String _events(String s) => 'notif.events.$s';

  @override
  Future<Set<String>> readIds(String scope) async =>
      ((await SharedPreferences.getInstance()).getStringList(_read(scope)) ?? const <String>[]).toSet();

  @override
  Future<void> markRead(String scope, Iterable<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    final all = <String>{...(prefs.getStringList(_read(scope)) ?? const <String>[]), ...ids}.toList();
    // Old ids age out so the list cannot grow without end.
    await prefs.setStringList(_read(scope), all.length > _maxReadIds ? all.sublist(all.length - _maxReadIds) : all);
  }

  @override
  Future<List<LoggedEvent>> events(String scope) async {
    final raw = (await SharedPreferences.getInstance()).getString(_events(scope));
    if (raw == null) return const <LoggedEvent>[];
    try {
      return [for (final j in jsonDecode(raw) as List<dynamic>) LoggedEvent.fromJson(j as Map<String, dynamic>)];
    } catch (_) {
      return const <LoggedEvent>[];
    }
  }

  @override
  Future<void> addEvent(String scope, LoggedEvent event) async {
    final prefs = await SharedPreferences.getInstance();
    final list = [...await events(scope), event];
    final kept = list.length > _maxEvents ? list.sublist(list.length - _maxEvents) : list;
    await prefs.setString(_events(scope), jsonEncode([for (final e in kept) e.toJson()]));
  }
}
