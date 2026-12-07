import 'package:spenticals/core/local/category_scope.dart';
import 'package:spenticals/core/local/profiles/pin_hasher.dart';
import 'package:spenticals/core/local/profiles/registry_database.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

/// A profile as the UI sees it (no hash).
class LocalProfile {
  const LocalProfile({
    required this.id,
    required this.displayName,
    this.avatar,
    required this.createdAt,
  });

  final String id;
  final String displayName;
  final String? avatar;
  final DateTime createdAt;

  LocalIdentity get identity => LocalIdentity(userId: id, userName: displayName);
}

class ProfileException implements Exception {
  const ProfileException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Creates, lists and authenticates local profiles. Each profile owns one database file, so a PIN only guards the
/// app; isolation between profiles is the separate file.
class ProfileRegistry {
  ProfileRegistry(this._db, {this.hasher = const PinHasher(), DateTime Function()? clock})
      : _clock = clock ?? DateTime.now;

  final RegistryDatabase _db;
  final PinHasher hasher;
  final DateTime Function() _clock;

  LocalProfile _toProfile(ProfileRecord r) => LocalProfile(
        id: r.id,
        displayName: r.displayName,
        avatar: r.avatar,
        createdAt: DateTime.fromMillisecondsSinceEpoch(r.createdAt),
      );

  Future<List<LocalProfile>> list() async {
    final rows = await (_db.select(_db.profiles)
          ..orderBy(<OrderClauseGenerator<$ProfilesTable>>[(p) => OrderingTerm.asc(p.createdAt)]))
        .get();
    return <LocalProfile>[for (final r in rows) _toProfile(r)];
  }

  Future<LocalProfile> create({
    required String displayName,
    required String pin,
    String? avatar,
  }) async {
    final String name;
    try {
      name = normalizeName(displayName, 'name');
    } on FormatException catch (e) {
      throw ProfileException(e.message);
    }
    final bad = PinHasher.validate(pin);
    if (bad != null) throw ProfileException(bad);
    final existing = await list();
    if (existing.any((p) => p.displayName.toLowerCase() == name.toLowerCase())) {
      throw ProfileException("A profile named '$name' already exists");
    }
    final id = const Uuid().v4();
    final now = _clock().millisecondsSinceEpoch;
    await _db.into(_db.profiles).insert(ProfilesCompanion.insert(
          id: id,
          displayName: name,
          pinHash: await hasher.hash(pin),
          avatar: Value<String?>(avatar),
          createdAt: now,
        ));
    return _toProfile(await (_db.select(_db.profiles)..where((p) => p.id.equals(id))).getSingle());
  }

  Future<ProfileRecord?> _record(String id) =>
      (_db.select(_db.profiles)..where((p) => p.id.equals(id))).getSingleOrNull();

  /// True when [pin] is the profile's PIN. Unknown profile: false.
  Future<bool> verifyPin(String profileId, String pin) async {
    final r = await _record(profileId);
    if (r == null) return false;
    final ok = await hasher.verify(pin, r.pinHash);
    if (ok) {
      await (_db.update(_db.profiles)..where((p) => p.id.equals(profileId))).write(
          ProfilesCompanion(lastOpenedAt: Value<int?>(_clock().millisecondsSinceEpoch)));
    }
    return ok;
  }

  Future<void> changePin(String profileId, String oldPin, String newPin) async {
    final bad = PinHasher.validate(newPin);
    if (bad != null) throw ProfileException(bad);
    if (!await verifyPin(profileId, oldPin)) throw const ProfileException('Wrong PIN');
    await (_db.update(_db.profiles)..where((p) => p.id.equals(profileId)))
        .write(ProfilesCompanion(pinHash: Value<String>(await hasher.hash(newPin))));
  }

  /// The stored hash text of a profile (tests check it is not the PIN).
  Future<String?> storedHash(String profileId) async => (await _record(profileId))?.pinHash;

  /// Removes the registry row. The caller deletes the profile's database file.
  Future<void> remove(String profileId) =>
      (_db.delete(_db.profiles)..where((p) => p.id.equals(profileId))).go();
}
