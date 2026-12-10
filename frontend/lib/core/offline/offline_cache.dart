import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// What an online profile keeps on the phone so it can be used without a connection: the last answers of the server,
/// who is signed in, and the entries waiting to be sent. Everything is kept per profile ([scope] = profile id).
class OfflineCache {
  const OfflineCache();

  /// Oldest answers are dropped beyond this, so the store cannot grow without end.
  static const int maxResponses = 150;

  String _response(String scope, String key) => 'offline.$scope.get.$key';
  String _index(String scope) => 'offline.$scope.index';
  String _value(String scope, String name) => 'offline.$scope.$name';

  Future<void> saveResponse(String scope, String key, Object? data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_response(scope, key), jsonEncode(data));
    final index = <String>[...?prefs.getStringList(_index(scope))]
      ..remove(key)
      ..add(key);
    while (index.length > maxResponses) {
      await prefs.remove(_response(scope, index.removeAt(0)));
    }
    await prefs.setStringList(_index(scope), index);
  }

  Future<Object?> readResponse(String scope, String key) => _decode(_response(scope, key));

  Future<void> save(String scope, String name, Object? data) async =>
      (await SharedPreferences.getInstance()).setString(_value(scope, name), jsonEncode(data));

  Future<Object?> read(String scope, String name) => _decode(_value(scope, name));

  /// Removes everything of a profile (it is leaving this phone).
  Future<void> clear(String scope) async {
    final prefs = await SharedPreferences.getInstance();
    for (final k in prefs.getKeys().where((k) => k.startsWith('offline.$scope.')).toList()) {
      await prefs.remove(k);
    }
  }

  Future<Object?> _decode(String key) async {
    final raw = (await SharedPreferences.getInstance()).getString(key);
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Object?;
    } on FormatException {
      return null;
    }
  }
}
